require "rails_helper"

RSpec.describe FreeFormSessionService do
  let(:user) { create(:user) }

  subject { FreeFormSessionService.new(user) }

  describe "#compute_allowed_stress" do
    it "returns default stress budget when no history" do
      allowed = subject.compute_allowed_stress(1.0)
      expect(allowed).to eq(FreeFormSessionService::DEFAULT_STRESS_BUDGET)
    end

    it "scales by capacity" do
      allowed = subject.compute_allowed_stress(0.8)
      expect(allowed).to eq(FreeFormSessionService::DEFAULT_STRESS_BUDGET * 0.8)
    end

    it "uses average of recent completed sessions" do
      plan = create(:plan, user: user)
      ps = create(:planned_session, plan: plan)

      create(:workout_log, :completed, user: user, planned_session: ps, actual_stress: 4000.0, completed_at: 3.days.ago)

      ps2 = create(:planned_session, plan: plan, date: 1.day.ago)
      create(:workout_log, :completed, user: user, planned_session: ps2, actual_stress: 6000.0, completed_at: 1.day.ago)

      allowed = subject.compute_allowed_stress(1.0)
      expect(allowed).to eq(5000.0) # avg of 4000 and 6000
    end

    it "ignores sessions older than 14 days" do
      plan = create(:plan, user: user)
      ps = create(:planned_session, plan: plan, date: 20.days.ago)
      create(:workout_log, :completed, user: user, planned_session: ps, actual_stress: 10000.0, completed_at: 20.days.ago)

      allowed = subject.compute_allowed_stress(1.0)
      expect(allowed).to eq(FreeFormSessionService::DEFAULT_STRESS_BUDGET) # falls back to default
    end
  end

  describe "#generate_feedback" do
    let(:workout_log) { create(:workout_log, :free_form, user: user, allowed_stress: 1000.0, actual_stress: 0.0) }

    it "returns warning when stress exceeds limit" do
      workout_log.update!(actual_stress: 1100.0)
      feedback = subject.generate_feedback(workout_log, 7.0)
      expect(feedback[:type]).to eq(:warning)
    end

    it "returns caution when approaching limit" do
      workout_log.update!(actual_stress: 900.0)
      feedback = subject.generate_feedback(workout_log, 7.0)
      expect(feedback[:type]).to eq(:caution)
    end

    it "returns caution for very high RPE" do
      workout_log.update!(actual_stress: 100.0)
      feedback = subject.generate_feedback(workout_log, 9.5)
      expect(feedback[:type]).to eq(:caution)
    end

    it "returns positive for low RPE" do
      workout_log.update!(actual_stress: 100.0)
      feedback = subject.generate_feedback(workout_log, 5.0)
      expect(feedback[:type]).to eq(:positive)
    end

    it "returns info when on track" do
      workout_log.update!(actual_stress: 500.0)
      feedback = subject.generate_feedback(workout_log, 7.0)
      expect(feedback[:type]).to eq(:info)
    end
  end

  describe "#detect_fatigue" do
    let(:workout_log) { create(:workout_log, :free_form, user: user, allowed_stress: 5000.0) }

    it "returns nil with fewer than 2 sets" do
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 1, rpe: 9.5, reps: 8)
      result = subject.detect_fatigue(workout_log, "Bench Press")
      expect(result).to be_nil
    end

    it "detects fatigue when 2 consecutive sets have RPE >= 9 and decreasing reps" do
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 1, rpe: 9.0, reps: 8)
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 2, rpe: 9.5, reps: 6)

      result = subject.detect_fatigue(workout_log, "Bench Press")
      expect(result).not_to be_nil
      expect(result[:type]).to eq(:caution)
      expect(result[:message]).to include("Fatigue detected")
    end

    it "does not trigger when RPE is below 9" do
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 1, rpe: 8.0, reps: 8)
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 2, rpe: 8.5, reps: 6)

      result = subject.detect_fatigue(workout_log, "Bench Press")
      expect(result).to be_nil
    end

    it "does not trigger when reps are not decreasing" do
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 1, rpe: 9.0, reps: 8)
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 2, rpe: 9.5, reps: 8)

      result = subject.detect_fatigue(workout_log, "Bench Press")
      expect(result).to be_nil
    end

    it "only considers the specified exercise" do
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Bench Press", set_number: 1, rpe: 9.0, reps: 8)
      create(:exercise_set_log, workout_log: workout_log, exercise_name: "Squat", set_number: 1, rpe: 9.5, reps: 6)

      result = subject.detect_fatigue(workout_log, "Bench Press")
      expect(result).to be_nil
    end
  end
end
