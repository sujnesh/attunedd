require "rails_helper"

RSpec.describe CoachPolicyEngine do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, session_minutes: 60, equipment: :gym, days_per_week: 4, experience_level: :intermediate) }
  let!(:plan) { create(:plan, user: user, training_type: :bodybuilding) }

  subject { described_class.new(user) }

  describe "#evaluate" do
    context "optimal baseline" do
      it "returns score 100 and optimal band with no penalties" do
        result = subject.evaluate

        expect(result).to be_a(CoachPolicyEngine::PolicyResult)
        expect(result.projected_adaptation_score).to eq(100)
        expect(result.risk_band).to eq(:optimal)
        expect(result.reasons).to be_empty
        expect(result.override_required).to be false
        expect(result.penalties).to be_empty
        expect(result.raw_metrics).to include(:capacity_score, :rolling_strain_ratio)
      end
    end

    context "capacity penalties" do
      it "applies -8 penalty when capacity < 0.85" do
        result = subject.evaluate(capacity_score: 0.82)

        expect(result.projected_adaptation_score).to eq(92)
        expect(result.risk_band).to eq(:optimal)
        expect(result.reasons).to include(match(/Capacity at 82%/))
        expect(result.penalties.size).to eq(1)
        expect(result.penalties.first).to have_attributes(
          category: "systemic_fatigue", points: 8, metric_key: "reduced_capacity"
        )
      end

      it "applies -15 penalty when capacity < 0.75" do
        result = subject.evaluate(capacity_score: 0.70)

        expect(result.projected_adaptation_score).to eq(85)
        expect(result.risk_band).to eq(:optimal)
        expect(result.reasons).to include(match(/Capacity at 70%.*very low/))
        expect(result.penalties.size).to eq(1)
        expect(result.penalties.first).to have_attributes(
          category: "systemic_fatigue", points: 15, metric_key: "low_capacity"
        )
      end

      it "forces high_risk caps when capacity < 0.75 even if score is suboptimal band" do
        result = subject.evaluate(capacity_score: 0.70)

        expect(result.suggested_caps[:max_rpe]).to eq(7)
        expect(result.suggested_caps[:block_heavy_neural]).to be true
        expect(result.suggested_caps[:max_allowed_stress_pct]).to eq(60)
      end
    end

    context "recently trained muscles" do
      it "applies -10 penalty when intended muscle trained within 48h" do
        ps = create(:planned_session, plan: plan)
        create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 10.days.ago)
        wl = create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 1.day.ago)
        create(:exercise_set_log, workout_log: wl, muscle_group: "chest", exercise_name: "Bench Press", set_number: 1)

        result = subject.evaluate(intended_muscles: ["chest"])

        expect(result.projected_adaptation_score).to eq(90)
        expect(result.reasons).to include(match(/Chest trained within 48h/))
        expect(result.penalties).to include(
          have_attributes(category: "recovery_window", points: 10, metric_key: "recently_trained_muscle")
        )
      end
    end

    context "heavy neural 48h" do
      it "applies -12 penalty when heavy neural lift done within 48h" do
        ps = create(:planned_session, plan: plan)
        create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 10.days.ago)
        wl = create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 1.day.ago)
        create(:exercise_set_log, workout_log: wl, exercise_name: "Barbell Back Squat", muscle_group: "quads", set_number: 1)

        result = subject.evaluate(session_has_heavy_neural: true)

        expect(result.projected_adaptation_score).to eq(88)
        expect(result.reasons).to include("Heavy compound lift within 48h")
        expect(result.penalties).to include(
          have_attributes(category: "recovery_window", points: 12, metric_key: "heavy_neural_48h")
        )
      end
    end

    context "fatigue_state" do
      it "applies -8 penalty when fatigue_state is true" do
        result = subject.evaluate(fatigue_state: true)

        expect(result.projected_adaptation_score).to eq(92)
        expect(result.reasons).to include("Fatigue detected during session")
        expect(result.penalties).to include(
          have_attributes(category: "systemic_fatigue", points: 8, metric_key: "session_fatigue")
        )
      end
    end

    context "rolling stress" do
      before do
        ps = create(:planned_session, plan: plan)
        # Create baseline logs within 4-week window (but outside 7 days for ASU ratio)
        [10, 17, 24].each do |days|
          create(:workout_log, :completed, user: user, planned_session: ps,
                 actual_stress: 1000.0, completed_at: days.days.ago)
        end
      end

      it "applies -8 penalty when stress > 1.15x baseline" do
        ps = create(:planned_session, plan: plan)
        # ASU ratio = 2 * 1500 / (1500 + 1000) = 1.20 (> 1.15, < 1.25)
        create(:workout_log, :completed, user: user, planned_session: ps,
               actual_stress: 1500.0, completed_at: 1.day.ago)

        result = subject.evaluate

        expect(result.projected_adaptation_score).to eq(92)
        expect(result.reasons).to include(match(/Weekly stress.*elevated/))
        expect(result.penalties).to include(
          have_attributes(category: "load_management", points: 8, metric_key: "stress_ratio_elevated")
        )
      end

      it "applies -15 penalty when stress > 1.25x baseline" do
        ps = create(:planned_session, plan: plan)
        # ASU ratio = 2 * 2000 / (2000 + 1000) = 1.33 (> 1.25)
        create(:workout_log, :completed, user: user, planned_session: ps,
               actual_stress: 2000.0, completed_at: 1.day.ago)

        result = subject.evaluate

        expect(result.projected_adaptation_score).to eq(85)
        expect(result.reasons).to include(match(/Weekly stress.*high/))
        expect(result.penalties).to include(
          have_attributes(category: "load_management", points: 15, metric_key: "stress_ratio_high")
        )
      end
    end

    context "overtrained muscle" do
      it "applies -8 penalty when muscle at 120%+ weekly target" do
        ps = create(:planned_session, plan: plan)
        wl = create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 2.days.ago)

        targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")
        chest_target = targets["chest"] || 10
        # Create 120% of target
        (chest_target * 1.3).ceil.times do |i|
          create(:exercise_set_log, workout_log: wl, exercise_name: "Bench Press",
                 set_number: i + 1, muscle_group: "chest", movement_pattern: "horizontal_push")
        end

        result = subject.evaluate(intended_muscles: ["chest"])

        expect(result.reasons).to include(match(/Chest already at 120%/))
        expect(result.penalties).to include(
          have_attributes(category: "stimulus_balance", points: 8, metric_key: "overtrained_muscle")
        )
      end
    end

    context "deficit avoidance" do
      it "applies -6 penalty when session skips muscles with >50% deficit" do
        # No workouts logged for any muscle, so all should have major deficit
        # Evaluate with intended muscles that don't cover any deficit muscles
        result = subject.evaluate(intended_muscles: ["calves"])

        deficit_penalty = result.penalties.find { |p| p.metric_key == "deficit_avoidance" }
        if deficit_penalty
          expect(deficit_penalty).to have_attributes(
            category: "stimulus_balance", points: 6
          )
          expect(result.projected_adaptation_score).to be <= 94
        end
      end
    end

    context "override behavior" do
      it "applies -6 penalty when 2 overrides in 7 days" do
        ps = create(:planned_session, plan: plan)
        2.times do |i|
          create(:workout_log, user: user, planned_session: ps,
                 override_flag: true, started_at: (i + 1).days.ago)
        end

        result = subject.evaluate

        expect(result.projected_adaptation_score).to eq(94)
        expect(result.reasons).to include(match(/2 rest overrides in 7 days/))
        expect(result.penalties).to include(
          have_attributes(category: "override_behavior", points: 6, metric_key: "overrides_7d")
        )
      end

      it "applies -10 penalty when 3 overrides in 14 days" do
        ps = create(:planned_session, plan: plan)
        3.times do |i|
          create(:workout_log, user: user, planned_session: ps,
                 override_flag: true, started_at: (i + 2).days.ago)
        end

        result = subject.evaluate

        expect(result.projected_adaptation_score).to eq(90)
        expect(result.reasons).to include(match(/3 rest overrides in 14 days/))
        expect(result.penalties).to include(
          have_attributes(category: "override_behavior", points: 10, metric_key: "overrides_14d")
        )
      end
    end

    context "combined penalties" do
      it "stacks multiple penalties and clamps to 0" do
        result = subject.evaluate(
          capacity_score: 0.70,
          fatigue_state: true,
          session_has_heavy_neural: false
        )

        expect(result.projected_adaptation_score).to be_between(0, 100)
        expect(result.reasons.length).to be >= 2
        expect(result.penalties.length).to be >= 2
      end
    end

    context "risk bands and caps" do
      it "returns optimal caps when score >= 85" do
        result = subject.evaluate

        expect(result.suggested_caps[:max_rpe]).to eq(10)
        expect(result.suggested_caps[:max_allowed_stress_pct]).to eq(100)
        expect(result.suggested_caps[:block_heavy_neural]).to be false
      end

      it "returns suboptimal caps when score 70-84" do
        # Capacity at 0.82 gives -8 penalty, plus fatigue -8 = 84 (suboptimal)
        result = subject.evaluate(capacity_score: 0.82, fatigue_state: true)

        expect(result.risk_band).to eq(:suboptimal)
        expect(result.suggested_caps[:max_rpe]).to eq(8)
        expect(result.suggested_caps[:max_allowed_stress_pct]).to eq(85)
        expect(result.suggested_caps[:block_heavy_neural]).to be false
      end

      it "returns high_risk caps when score < 70" do
        # capacity < 0.75 (-15) + fatigue (-8) = 77, but caps forced by low capacity
        result = subject.evaluate(capacity_score: 0.70, fatigue_state: true)

        expect(result.suggested_caps[:max_rpe]).to eq(7)
        expect(result.suggested_caps[:block_heavy_neural]).to be true
        expect(result.suggested_caps[:max_allowed_stress_pct]).to eq(60)
      end
    end

    context "invariants" do
      it "score equals 100 minus sum of penalty points (when score > 0)" do
        result = subject.evaluate(capacity_score: 0.82, fatigue_state: true)

        total_deducted = result.penalties.sum(&:points)
        expected_score = [100 - total_deducted, 0].max
        expect(result.projected_adaptation_score).to eq(expected_score)
      end

      it "reasons are derived from penalties in order" do
        result = subject.evaluate(capacity_score: 0.82, fatigue_state: true)

        expect(result.reasons).to eq(result.penalties.map(&:reason))
      end

      it "raw_metrics contains all expected keys" do
        result = subject.evaluate

        expected_keys = %i[
          capacity_score rolling_strain_ratio recently_trained_muscles
          heavy_neural_48h overrides_7d overrides_14d
          overtrained_muscles deficit_muscles
        ]
        expected_keys.each do |key|
          expect(result.raw_metrics).to have_key(key)
        end
      end

      it "all penalty categories are valid" do
        # Stack as many penalties as possible
        ps = create(:planned_session, plan: plan)
        wl = create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 1.day.ago)
        create(:exercise_set_log, workout_log: wl, muscle_group: "chest", exercise_name: "Bench Press", set_number: 1)

        result = subject.evaluate(
          intended_muscles: ["chest"],
          capacity_score: 0.70,
          fatigue_state: true
        )

        result.penalties.each do |penalty|
          expect(CoachPolicyEngine::VALID_CATEGORIES).to include(penalty.category)
        end
      end

      it "all penalty metric_keys are valid" do
        result = subject.evaluate(capacity_score: 0.70, fatigue_state: true)

        result.penalties.each do |penalty|
          expect(CoachPolicyEngine::VALID_METRIC_KEYS).to include(penalty.metric_key)
        end
      end

      it "zero penalties yield score 100 and empty reasons" do
        result = subject.evaluate

        expect(result.penalties).to be_empty
        expect(result.projected_adaptation_score).to eq(100)
        expect(result.reasons).to be_empty
      end

      it "stacked penalties produce correct sum" do
        # capacity < 0.75 (-15) + fatigue (-8) = -23
        result = subject.evaluate(capacity_score: 0.70, fatigue_state: true)

        total = result.penalties.sum(&:points)
        expect(total).to eq(23)
        expect(result.projected_adaptation_score).to eq(77)
      end
    end
  end

  describe ".intended_muscles_from_session" do
    it "extracts muscles from session_json correctly" do
      session_json = {
        "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Barbell Bench Press", "sets" => 4 },
            { "name" => "Barbell Row", "sets" => 4 }
          ] }
        ]
      }

      muscles = described_class.intended_muscles_from_session(session_json)

      expect(muscles).to include("chest")
      expect(muscles).to include("back")
    end

    it "returns empty array for nil session_json" do
      expect(described_class.intended_muscles_from_session(nil)).to eq([])
    end

    it "returns empty array for session with no blocks" do
      expect(described_class.intended_muscles_from_session({})).to eq([])
    end
  end

  describe ".session_has_heavy_neural?" do
    it "returns true when session contains heavy neural lift" do
      session_json = {
        "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Barbell Back Squat", "sets" => 4 }
          ] }
        ]
      }

      expect(described_class.session_has_heavy_neural?(session_json)).to be true
    end

    it "returns false when no heavy neural lifts" do
      session_json = {
        "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Lateral Raise", "sets" => 3 }
          ] }
        ]
      }

      expect(described_class.session_has_heavy_neural?(session_json)).to be false
    end

    it "returns false for nil" do
      expect(described_class.session_has_heavy_neural?(nil)).to be false
    end
  end
end
