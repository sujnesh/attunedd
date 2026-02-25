require "rails_helper"

RSpec.describe ParserDecisionEngine do
  def build_result(exercise:, sets:, unit: nil, confidence: 0.90, layer: :regex, raw_input: "")
    WorkoutParser::Result.new(
      exercise: exercise, sets: sets, unit: unit,
      confidence: confidence, layer: layer, raw_input: raw_input
    )
  end

  def build_set(weight: nil, reps: nil, rpe: nil)
    WorkoutParser::SetData.new(weight: weight, reps: reps, rpe: rpe)
  end

  subject(:result) { described_class.new(raw_text, parsed_output).call }

  describe "#call" do
    context "with perfect input" do
      let(:raw_text) { "bench press 80x8" }
      let(:parsed_output) do
        build_result(exercise: "Barbell Bench Press", sets: [build_set(weight: 80, reps: 8)])
      end

      it "accepts with full confidence and no reasons" do
        expect(result.decision).to eq(:accept)
        expect(result.confidence).to be_within(0.001).of(1.0)
        expect(result.reasons).to be_empty
      end
    end

    context "with missing reps on one set" do
      let(:raw_text) { "bench press 80" }
      let(:parsed_output) do
        build_result(exercise: "Barbell Bench Press", sets: [build_set(weight: 80, reps: nil)])
      end

      it "applies missing reps penalty" do
        expect(result.confidence).to be_within(0.001).of(0.85)
        expect(result.decision).to eq(:accept)
        expect(result.reasons).to include(match(/Missing reps/))
      end
    end

    context "with unknown exercise" do
      let(:raw_text) { "80x8" }
      let(:parsed_output) do
        build_result(exercise: "Zibbleflex", sets: [build_set(weight: 80, reps: 8)])
      end

      it "applies unknown exercise penalty" do
        expect(result.reasons).to include(match(/not found in catalog/))
        expect(result.confidence).to be < 1.0
      end
    end

    context "with nil exercise" do
      let(:raw_text) { "80x8" }
      let(:parsed_output) do
        build_result(exercise: nil, sets: [build_set(weight: 80, reps: 8)])
      end

      it "skips unknown exercise penalty" do
        expect(result.decision).to eq(:accept)
        expect(result.confidence).to be_within(0.001).of(1.0)
        expect(result.reasons).not_to include(match(/not found in catalog/))
      end
    end

    context "with mixed errors (unknown exercise + nil weight + nil reps)" do
      let(:raw_text) { "80" }
      let(:parsed_output) do
        build_result(exercise: "Zibbleflex", sets: [build_set(weight: nil, reps: nil)])
      end

      it "stacks multiple penalties" do
        expect(result.confidence).to be < 0.60
        expect(result.reasons.size).to be >= 3
      end
    end

    context "with garbage input" do
      let(:raw_text) { "asdfgh" }
      let(:parsed_output) do
        build_result(exercise: "asdfgh", sets: [])
      end

      it "rejects with very low confidence" do
        expect(result.decision).to eq(:reject)
        expect(result.confidence).to be < 0.40
      end
    end

    context "with invalid numbers (weight > 1000)" do
      let(:raw_text) { "bench press 1500x8" }
      let(:parsed_output) do
        build_result(exercise: "Barbell Bench Press", sets: [build_set(weight: 1500, reps: 8)])
      end

      it "applies invalid numbers penalty" do
        expect(result.reasons).to include(match(/Invalid numbers/))
        expect(result.confidence).to be_within(0.001).of(0.80)
      end
    end

    context "with enough penalties to exceed 1.0" do
      let(:raw_text) { "asdfgh foo bar baz" }
      let(:parsed_output) do
        build_result(exercise: "asdfgh", sets: [])
      end

      it "clamps confidence to 0.0" do
        expect(result.confidence).to be >= 0.0
        expect(result.decision).to eq(:reject)
      end
    end

    context "with confidence exactly at 0.85 boundary" do
      let(:raw_text) { "bench press 80" }
      let(:parsed_output) do
        build_result(exercise: "Barbell Bench Press", sets: [build_set(weight: 80, reps: nil)])
      end

      it "routes to accept" do
        expect(result.confidence).to be_within(0.001).of(0.85)
        expect(result.decision).to eq(:accept)
      end
    end

    context "with confidence exactly at 0.60 boundary" do
      let(:raw_text) { "80" }
      let(:parsed_output) do
        build_result(exercise: "Zibbleflex", sets: [build_set(weight: 80, reps: nil)])
      end

      it "routes to retry_parse" do
        # unknown_exercise(-0.25) + missing_reps(-0.15) = -0.40
        expect(result.confidence).to be_within(0.001).of(0.60)
        expect(result.decision).to eq(:retry_parse)
      end
    end

    context "with confidence exactly at 0.40 boundary" do
      let(:raw_text) { "80 a b" }
      let(:parsed_output) do
        build_result(exercise: "Zibbleflex", sets: [build_set(weight: 80, reps: nil)])
      end

      it "routes to llm_fallback" do
        # unknown_exercise(-0.25) + missing_reps(-0.15) + 2 ambiguous tokens(-0.20) = -0.60
        expect(result.confidence).to be_within(0.001).of(0.40)
        expect(result.decision).to eq(:llm_fallback)
      end
    end

    context 'success criteria: "80x8,8,6"' do
      let(:raw_text) { "80x8,8,6" }
      let(:parsed_output) do
        build_result(
          exercise: nil,
          sets: [
            build_set(weight: 80, reps: 8),
            build_set(weight: 80, reps: 8),
            build_set(weight: 80, reps: 6)
          ]
        )
      end

      it "accepts with full confidence" do
        expect(result.decision).to eq(:accept)
        expect(result.confidence).to be_within(0.001).of(1.0)
      end
    end

    context 'success criteria: "bench 80 maybe 8?"' do
      let(:raw_text) { "bench 80 maybe 8?" }
      let(:parsed_output) do
        build_result(
          exercise: "Barbell Bench Press",
          sets: [build_set(weight: 80, reps: nil)]
        )
      end

      it "routes to llm_fallback" do
        # missing_reps(-0.15) + ambiguous "maybe"(-0.10) + fragment "maybe"(-0.20) = -0.45
        expect(result.decision).to eq(:llm_fallback)
        expect(result.confidence).to be_within(0.001).of(0.55)
      end
    end

    context 'success criteria: "asdfgh"' do
      let(:raw_text) { "asdfgh" }
      let(:parsed_output) do
        build_result(exercise: "asdfgh", sets: [])
      end

      it "rejects" do
        # missing_weight(-0.15) + missing_reps(-0.15) + unknown_exercise(-0.25) + ambiguous(-0.10) = -0.65
        expect(result.decision).to eq(:reject)
        expect(result.confidence).to be_within(0.001).of(0.35)
      end
    end

    context 'success criteria: "bench 80x"' do
      let(:raw_text) { "bench 80x" }
      let(:parsed_output) do
        build_result(
          exercise: "bench",
          sets: [build_set(weight: 80, reps: nil)]
        )
      end

      it "routes to retry_parse" do
        # missing_reps(-0.15) + unknown_exercise(-0.25) = -0.40
        expect(result.decision).to eq(:retry_parse)
        expect(result.confidence).to be_within(0.001).of(0.60)
      end
    end

    context "with nil parsed_output" do
      let(:raw_text) { "anything" }
      let(:parsed_output) { nil }

      it "rejects with zero confidence" do
        expect(result.decision).to eq(:reject)
        expect(result.confidence).to eq(0.0)
        expect(result.reasons).to eq(["No parsed output"])
      end
    end

    context "with duplicate sets mismatch" do
      let(:raw_text) { "3x8 bench 80" }
      let(:parsed_output) do
        build_result(
          exercise: "Barbell Bench Press",
          sets: [build_set(weight: 80, reps: 8)]
        )
      end

      it "applies duplicate sets mismatch penalty" do
        expect(result.reasons).to include(match(/implies 3 sets but only 1 set was parsed/))
      end
    end

    context "with empty sets" do
      let(:raw_text) { "bench press" }
      let(:parsed_output) do
        build_result(exercise: "Barbell Bench Press", sets: [])
      end

      it "triggers both missing weight and missing reps" do
        expect(result.reasons).to include(match(/No weight data/))
        expect(result.reasons).to include(match(/No reps data/))
      end
    end
  end
end
