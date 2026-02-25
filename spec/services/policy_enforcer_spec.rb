require "rails_helper"

RSpec.describe PolicyEnforcer do
  let(:user) { create(:user) }
  let(:plan) { create(:plan, user: user) }
  let(:planned_session) { create(:planned_session, plan: plan) }

  describe ".check" do
    context "when policy_caps is empty" do
      let(:workout_log) { create(:workout_log, user: user, planned_session: planned_session, policy_caps: {}) }

      it "returns nil" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Bench Press", rpe: 9.0
        )
        expect(result).to be_nil
      end
    end

    context "when policy_caps is nil" do
      let(:workout_log) { create(:workout_log, user: user, planned_session: planned_session, policy_caps: nil) }

      it "returns nil" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Bench Press", rpe: 9.0
        )
        expect(result).to be_nil
      end
    end

    context "when all checks pass (optimal caps)" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false })
      end

      it "returns nil" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Lateral Raise", rpe: 8.0
        )
        expect(result).to be_nil
      end
    end

    context "RPE cap violation" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { max_rpe: 7, max_allowed_stress_pct: 100, block_heavy_neural: false })
      end

      it "returns :rpe_cap violation when RPE exceeds max_rpe" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Lateral Raise", rpe: 8.5
        )

        expect(result).to be_a(PolicyEnforcer::Violation)
        expect(result.type).to eq(:rpe_cap)
        expect(result.message).to include("RPE 8.5")
        expect(result.message).to include("7")
        expect(result.details[:rpe]).to eq(8.5)
        expect(result.details[:max_rpe]).to eq(7.0)
      end
    end

    context "heavy neural block" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true })
      end

      it "returns :heavy_neural_block when exercise is heavy neural and block is true" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Barbell Back Squat", rpe: 6.0
        )

        expect(result).to be_a(PolicyEnforcer::Violation)
        expect(result.type).to eq(:heavy_neural_block)
        expect(result.message).to include("Barbell Back Squat")
        expect(result.message).to include("blocked")
      end
    end

    context "no heavy neural block when cap is false" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false })
      end

      it "returns nil for heavy neural exercise" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Barbell Back Squat", rpe: 7.0
        )
        expect(result).to be_nil
      end
    end

    context "stress cap violation" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          allowed_stress: 100.0, actual_stress: 90.0,
          policy_caps: { max_rpe: 10, max_allowed_stress_pct: 85, block_heavy_neural: false })
      end

      it "returns :stress_cap when stress ratio exceeds max_allowed_stress_pct" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Lateral Raise", rpe: 7.0
        )

        expect(result).to be_a(PolicyEnforcer::Violation)
        expect(result.type).to eq(:stress_cap)
        expect(result.message).to include("90%")
        expect(result.message).to include("85")
      end
    end

    context "confirm_override bypasses all violations" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          allowed_stress: 100.0, actual_stress: 90.0,
          policy_caps: { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true })
      end

      it "returns nil when confirm_override is true" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Barbell Back Squat",
          rpe: 9.0, confirm_override: true
        )
        expect(result).to be_nil
      end
    end

    context "first violation returned when multiple apply" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true })
      end

      it "returns heavy_neural_block first (highest severity)" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Barbell Back Squat", rpe: 9.0
        )

        expect(result.type).to eq(:heavy_neural_block)
      end
    end

    context "handles string keys from JSONB" do
      let(:workout_log) do
        create(:workout_log, user: user, planned_session: planned_session,
          policy_caps: { "max_rpe" => 7, "max_allowed_stress_pct" => 100, "block_heavy_neural" => false })
      end

      it "correctly enforces caps stored with string keys" do
        result = described_class.check(
          workout_log: workout_log, exercise_name: "Lateral Raise", rpe: 8.5
        )

        expect(result).to be_a(PolicyEnforcer::Violation)
        expect(result.type).to eq(:rpe_cap)
      end
    end
  end
end
