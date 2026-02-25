require "rails_helper"

RSpec.describe InputInterpretationService do
  subject(:result) { described_class.new(raw_text).call }

  describe "#call" do
    context "with valid input 'bench 80x8,8,6'" do
      let(:raw_text) { "bench 80x8,8,6" }

      it "returns high_confidence with exercise name in preview" do
        expect(result[:status]).to eq("high_confidence")
        expect(result[:confidence]).to be >= 0.85
        expect(result[:exercise]).to eq("Barbell Bench Press")
        expect(result[:preview]).to include("Barbell Bench Press")
        expect(result[:sets].length).to eq(3)
      end
    end

    context "with empty input" do
      let(:raw_text) { "" }

      it "returns empty status with nil preview" do
        expect(result[:status]).to eq("empty")
        expect(result[:confidence]).to eq(0.0)
        expect(result[:preview]).to be_nil
        expect(result[:sets]).to be_empty
      end
    end

    context "with nil input" do
      let(:raw_text) { nil }

      it "returns empty status" do
        expect(result[:status]).to eq("empty")
        expect(result[:preview]).to be_nil
      end
    end

    context "with gibberish input" do
      let(:raw_text) { "asdfgh jklmno" }

      it "returns unrecognized with low confidence" do
        expect(result[:status]).to eq("unrecognized")
        expect(result[:confidence]).to be < 0.40
      end
    end

    context "with alias 'squat 140x5'" do
      let(:raw_text) { "squat 140x5" }

      it "resolves to canonical exercise name" do
        expect(result[:exercise]).to eq("Barbell Back Squat")
        expect(result[:preview]).to include("Barbell Back Squat")
      end
    end

    context "preview format with same-weight sets" do
      let(:raw_text) { "bench 80x8,8,6" }

      it "shows weight×reps on first set, just reps for same-weight rest" do
        preview = result[:preview]
        # Should be "Barbell Bench Press — 80×8, 8, 6"
        expect(preview).to match(/80\u00d78, 8, 6/)
      end
    end
  end
end
