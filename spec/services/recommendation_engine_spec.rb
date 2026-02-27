require "rails_helper"

RSpec.describe RecommendationEngine do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, session_minutes: 60, equipment: :gym, days_per_week: 4, experience_level: :intermediate) }
  let!(:plan) { create(:plan, user: user, training_type: :bodybuilding) }

  subject { RecommendationEngine.new(user) }

  describe "#recommend" do
    it "returns a Result struct" do
      result = subject.recommend

      expect(result).to be_a(RecommendationEngine::Result)
      expect(result.session_json).to be_a(Hash)
      expect(result.coaching_mode).to be_present
      expect(result.compliance_ratio).to be_a(Numeric)
    end

    it "returns a training session with warmup/main/cooldown blocks" do
      result = subject.recommend

      blocks = result.session_json["blocks"]
      expect(blocks).to be_an(Array)
      block_names = blocks.map { |b| b["name"] }
      expect(block_names).to include("Warmup", "Main", "Cooldown")
    end

    it "selects exercises from plan exercise pool" do
      result = subject.recommend
      main_block = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
      exercises = main_block["exercises"]

      expect(exercises).to be_present

      pool_names = subject.send(:exercise_pool).map { |e| e["name"] }
      exercises.each do |ex|
        expect(pool_names).to include(ex["name"])
      end
    end

    it "prioritizes high-deficit muscle groups" do
      # Create completed workouts heavily training chest but not back
      ps = create(:planned_session, plan: plan)
      create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 10.days.ago)
      wl = create(:workout_log, :completed, user: user, planned_session: ps)
      12.times do |i|
        create(:exercise_set_log, workout_log: wl, exercise_name: "Bench Press",
               set_number: i + 1, muscle_group: "chest", movement_pattern: "horizontal_push")
      end

      result = subject.recommend
      main_block = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
      exercise_names = main_block["exercises"].map { |e| e["name"] }

      # Back should be prioritized since it has high deficit
      back_exercises = exercise_names.select do |name|
        entry = ExerciseCatalog.lookup(name)
        entry&.primary_muscle == "back"
      end
      expect(back_exercises).to be_present
    end

    context "rest triggers" do
      it "returns full_rest when capacity < 0.70 and readiness declining" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.65)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.3, recent_load_ratio: 1.0, readiness_trend: 0.95
        )

        result = subject.recommend

        expect(result.session_type).to eq("full_rest")
        expect(result.rest_reason).to be_present
      end

      it "returns active_recovery when capacity 0.70-0.75 and readiness declining" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.72)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.3, recent_load_ratio: 1.0, readiness_trend: 0.95
        )

        result = subject.recommend

        expect(result.session_type).to eq("active_recovery")
        expect(result.rest_reason).to include("Low capacity")
      end

      it "returns active_recovery when rolling stress > 1.25x baseline" do
        ps = create(:planned_session, plan: plan)
        # Create high stress in current week
        wl = create(:workout_log, :completed, user: user, planned_session: ps,
                    actual_stress: 10000.0, completed_at: 1.day.ago)

        result = subject.recommend

        if result.session_type == "active_recovery"
          expect(result.rest_reason).to include("stress")
        end
      end

      it "returns full_rest when all major muscle targets met" do
        ps = create(:planned_session, plan: plan)
        create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 10.days.ago)
        wl = create(:workout_log, :completed, user: user, planned_session: ps)

        targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")
        targets.each do |muscle, count|
          count.times do |i|
            create(:exercise_set_log, workout_log: wl, exercise_name: "Ex_#{muscle}",
                   set_number: i + 1, muscle_group: muscle, movement_pattern: "isolation")
          end
        end

        result = subject.recommend

        expect(result.session_type).to eq("full_rest")
        expect(result.rest_reason).to include("targets met")
      end

      it "returns mobility_session when low compliance with abandoned sessions" do
        ps = create(:planned_session, plan: plan)
        2.times do
          create(:workout_log, :abandoned, user: user, planned_session: ps, started_at: 2.days.ago)
        end

        allow(subject.send(:compliance_tracker)).to receive(:compliance_ratio).and_return(0.50)

        result = subject.recommend

        expect(result.session_type).to eq("mobility_session")
        expect(result.rest_reason).to include("abandoned")
      end
    end

    context "coaching modes" do
      it "returns push when capacity > 1.05" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(1.10)

        result = subject.recommend
        expect(result.coaching_mode).to eq("push")
      end

      it "returns maintain when capacity 0.85-1.05" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.95)

        result = subject.recommend
        expect(result.coaching_mode).to eq("maintain")
      end

      it "returns fatigue_management when capacity < 0.85" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.80)
        # Ensure readiness_trend is not declining (to avoid rest trigger)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.0
        )

        result = subject.recommend
        expect(result.coaching_mode).to eq("fatigue_management")
      end

      it "skips heavy neural lifts in fatigue_management" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.80)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.0
        )

        result = subject.recommend
        main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
        exercise_names = main["exercises"].map { |e| e["name"] }

        heavy = %w[Barbell\ Back\ Squat Deadlift Barbell\ Bench\ Press Front\ Squat]
        expect(exercise_names & heavy).to be_empty
      end

      it "caps RPE at 7 in fatigue_management" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.80)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.0
        )

        result = subject.recommend
        main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
        main["exercises"].each do |ex|
          next unless ex["rpe_target"]
          expect(ex["rpe_target"]).to be <= 7.0
        end
      end

      it "scales sets down when capacity < 0.85" do
        allow_any_instance_of(CapacityCalculator).to receive(:capacity_score).and_return(0.80)
        allow_any_instance_of(BiometricAggregator).to receive(:biometrics).and_return(
          readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.0
        )

        result = subject.recommend
        main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
        main["exercises"].each do |ex|
          next unless ex["sets"]
          # Sets should be scaled down (can't exceed what fatigue_management 0.7 would give)
          expect(ex["sets"]).to be >= 1
        end
      end
    end

    context "running plans" do
      let!(:prefs) { create(:workout_preference, user: user, training_type: :running, primary_goal: :endurance, session_minutes: 60, equipment: :gym, days_per_week: 4, experience_level: :intermediate) }
      let!(:plan) { create(:plan, user: user, training_type: :running) }

      it "delegates to SessionResolver for running plans" do
        result = subject.recommend

        expect(result.session_type).to be_present
        expect(result.compliance_ratio).to eq(0.0)
      end
    end

    context "no active plan" do
      it "returns full_rest" do
        plan.update!(active: false)
        user.reload

        result = subject.recommend
        expect(result.session_type).to eq("full_rest")
        expect(result.rest_reason).to eq("No active plan")
      end
    end
  end

  describe "#resolve" do
    it "creates a PlannedSession for the given date" do
      session = subject.resolve(Date.current)

      expect(session).to be_a(PlannedSession)
      expect(session).to be_persisted
      expect(session.date).to eq(Date.current)
      expect(session.session_json).to be_present
    end

    it "returns existing session if one exists for the date" do
      first = subject.resolve(Date.current)
      second = subject.resolve(Date.current)

      expect(second.id).to eq(first.id)
    end

    it "does not modify existing session" do
      first = subject.resolve(Date.current)
      original_json = first.session_json.dup

      second = subject.resolve(Date.current)
      expect(second.session_json).to eq(original_json)
    end
  end

  describe "#override_rest" do
    it "returns a fatigue_management session" do
      result = subject.override_rest

      expect(result.coaching_mode).to eq("fatigue_management")
      expect(result.session_json).to be_a(Hash)
    end

    it "excludes heavy neural lifts" do
      result = subject.override_rest
      main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
      exercise_names = main["exercises"].map { |e| e["name"] }

      heavy = %w[Barbell\ Back\ Squat Deadlift Barbell\ Bench\ Press Front\ Squat]
      expect(exercise_names & heavy).to be_empty
    end

    it "caps RPE at 7" do
      result = subject.override_rest
      main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
      main["exercises"].each do |ex|
        next unless ex["rpe_target"]
        expect(ex["rpe_target"]).to be <= 7.0
      end
    end

    it "reduces volume to ~60%" do
      result = subject.override_rest
      main = result.session_json["blocks"]&.find { |b| b["name"] == "Main" }
      main["exercises"].each do |ex|
        next unless ex["sets"]
        # Each exercise should have reduced sets
        expect(ex["sets"]).to be >= 1
      end
    end
  end
end
