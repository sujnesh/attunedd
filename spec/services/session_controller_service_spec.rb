require "rails_helper"

RSpec.describe SessionControllerService do
  let(:user) { create(:user) }
  let(:plan) { create(:plan, user: user) }
  let(:planned_session) { create(:planned_session, plan: plan) }

  subject { SessionControllerService.new(user, planned_session) }

  describe "#start_workout" do
    it "creates a new workout log" do
      workout_log = subject.start_workout

      expect(workout_log).to be_persisted
      expect(workout_log).to be_in_progress
      expect(workout_log.user).to eq(user)
      expect(workout_log.planned_session).to eq(planned_session)
      expect(workout_log.capacity_score).to eq(1.0)
      expect(workout_log.planned_stress).to be > 0
      expect(workout_log.allowed_stress).to be > 0
    end

    it "returns existing in-progress log" do
      first = subject.start_workout
      second = subject.start_workout

      expect(second.id).to eq(first.id)
    end

    it "computes allowed_stress as planned × capacity" do
      workout_log = subject.start_workout

      expect(workout_log.allowed_stress).to eq(workout_log.planned_stress * workout_log.capacity_score)
    end
  end

  describe "#log_set" do
    let(:workout_log) { subject.start_workout }

    it "creates an exercise set log" do
      result = subject.log_set(
        workout_log,
        exercise_name: "Bench Press",
        set_number: 1,
        weight: 135,
        reps: 8,
        rpe: 7.5
      )

      set_log = result[:set_log]
      expect(set_log).to be_persisted
      expect(set_log.exercise_name).to eq("Bench Press")
      expect(set_log.set_number).to eq(1)
      expect(set_log.weight).to eq(135.0)
      expect(set_log.reps).to eq(8)
      expect(set_log.rpe).to eq(7.5)
      expect(set_log.stress_units).to be > 0
    end

    it "updates actual_stress on workout_log" do
      subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)

      workout_log.reload
      expect(workout_log.actual_stress).to be > 0
    end

    it "returns feedback hash" do
      result = subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)

      expect(result[:feedback]).to be_a(Hash)
      expect(result[:feedback]).to have_key(:type)
      expect(result[:feedback]).to have_key(:message)
    end

    it "handles bodyweight exercises (no weight)" do
      result = subject.log_set(workout_log, exercise_name: "Pull-ups", set_number: 1, weight: nil, reps: 10, rpe: 8)

      set_log = result[:set_log]
      expect(set_log.weight).to be_nil
      expect(set_log.stress_units).to be > 0
    end

    it "warns when stress exceeds allowed" do
      # Use an exercise not in the session template to avoid recalibration
      workout_log.update!(allowed_stress: 1.0)

      result = subject.log_set(workout_log, exercise_name: "Lateral Raise", set_number: 1, weight: 200, reps: 10, rpe: 9)

      expect(result[:feedback][:type]).to eq(:warning)
    end
  end

  describe "#complete_workout" do
    it "marks workout as completed" do
      workout_log = subject.start_workout
      subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)

      subject.complete_workout(workout_log)
      workout_log.reload

      expect(workout_log).to be_completed
      expect(workout_log.completed_at).to be_present
      expect(workout_log.actual_stress).to be > 0
    end
  end

  describe "#abandon_workout" do
    it "marks workout as abandoned" do
      workout_log = subject.start_workout
      subject.abandon_workout(workout_log)
      workout_log.reload

      expect(workout_log).to be_abandoned
      expect(workout_log.completed_at).to be_present
    end
  end

  describe "#start_workout_with_override" do
    it "creates workout with override_flag true and fatigue_management coaching_mode" do
      workout_log = subject.start_workout_with_override

      expect(workout_log).to be_persisted
      expect(workout_log.override_flag).to be true
      expect(workout_log.coaching_mode).to eq("fatigue_management")
    end

    it "reduces allowed_stress significantly" do
      normal_log = subject.start_workout
      normal_allowed = normal_log.allowed_stress

      # Reset for override
      normal_log.update!(status: :completed, completed_at: Time.current)

      override_log = subject.start_workout_with_override
      # Override: capacity × 0.75 × planned × 0.60
      # Normal: capacity × planned
      # Ratio ≈ 0.75 × 0.60 = 0.45
      expect(override_log.allowed_stress).to be < normal_allowed
    end
  end

  describe "override constraints in #log_set" do
    let(:workout_log) do
      log = subject.start_workout_with_override
      log
    end

    it "blocks heavy neural lifts during override" do
      result = subject.log_set(
        workout_log,
        exercise_name: "Barbell Back Squat",
        set_number: 1,
        weight: 225,
        reps: 5,
        rpe: 8
      )

      expect(result[:set_log]).to be_nil
      expect(result[:feedback][:type]).to eq(:warning)
      expect(result[:feedback][:message]).to include("not allowed")
      expect(result[:feedback][:suggestions]).to be_present
    end

    it "caps RPE at 7 during override" do
      result = subject.log_set(
        workout_log,
        exercise_name: "Lateral Raise",
        set_number: 1,
        weight: 20,
        reps: 12,
        rpe: 9.0
      )

      expect(result[:set_log]).to be_persisted
      expect(result[:set_log].rpe).to eq(7.0)
    end

    it "allows non-heavy lifts during override" do
      result = subject.log_set(
        workout_log,
        exercise_name: "Dumbbell Bench Press",
        set_number: 1,
        weight: 50,
        reps: 10,
        rpe: 6
      )

      expect(result[:set_log]).to be_persisted
    end
  end

  describe "muscle_group auto-population" do
    let(:workout_log) { subject.start_workout }

    it "populates muscle_group from ExerciseCatalog for known exercises" do
      result = subject.log_set(workout_log, exercise_name: "Barbell Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)

      set_log = result[:set_log]
      set_log.reload
      expect(set_log.muscle_group).to eq("chest")
      expect(set_log.movement_pattern).to eq("horizontal_push")
    end

    it "populates muscle_group for bodyweight exercises" do
      result = subject.log_set(workout_log, exercise_name: "Pull-ups", set_number: 1, weight: nil, reps: 10, rpe: 7)

      set_log = result[:set_log]
      set_log.reload
      expect(set_log.muscle_group).to eq("back")
      expect(set_log.movement_pattern).to eq("vertical_pull")
    end

    it "leaves muscle_group nil for unknown exercises" do
      result = subject.log_set(workout_log, exercise_name: "Unknown Exercise", set_number: 1, weight: 50, reps: 10, rpe: 7)

      set_log = result[:set_log]
      expect(set_log.muscle_group).to be_nil
    end
  end

  describe "fatigue detection" do
    let(:workout_log) { subject.start_workout }

    it "triggers caution on 2 consecutive degraded sets" do
      # Bench Press in the factory session has RPE target 7.5, rep_range 8-10 (midpoint 9)
      # Degraded: RPE >= 8.5 AND reps < 9
      subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 6, rpe: 9.0)
      result = subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 2, weight: 135, reps: 5, rpe: 9.5)

      expect(result[:feedback][:type]).to eq(:caution)
      expect(result[:feedback][:message]).to include("Fatigue detected")
    end

    it "does not trigger on a single bad set" do
      # First set is fine
      subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 10, rpe: 7.0)
      # Second set is bad
      result = subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 2, weight: 135, reps: 5, rpe: 9.5)

      # Should not be fatigue since first set was fine
      if result[:feedback][:type] == :caution
        expect(result[:feedback][:message]).not_to include("Fatigue detected")
      end
    end

    it "does not trigger when RPE is within range" do
      subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7.5)
      result = subject.log_set(workout_log, exercise_name: "Bench Press", set_number: 2, weight: 135, reps: 8, rpe: 7.5)

      expect(result[:feedback][:message]).not_to include("Fatigue detected")
    end
  end
end
