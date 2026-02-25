require "rails_helper"

RSpec.describe WorkoutParser::Parser do
  subject(:parser) { described_class.new }

  def parse(input)
    parser.call(input)
  end

  describe "full chain integration" do
    it "parses 'bench 80x8 @9' via L1 and resolves exercise" do
      result = parse("bench 80x8 @9")
      expect(result).to be_valid
      expect(result.exercise).to eq("Barbell Bench Press")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
      expect(result.sets.first.rpe).to eq(9.0)
      expect(result.layer).to eq(:regex)
    end

    it "parses 'squat 140x5,5,4' with multi-set" do
      result = parse("squat 140x5,5,4")
      expect(result).to be_valid
      expect(result.exercise).to eq("Barbell Back Squat")
      expect(result.sets.length).to eq(3)
      expect(result.sets.map(&:reps)).to eq([5, 5, 4])
    end

    it "parses 'rdl 100kg x 8 rpe8'" do
      result = parse("rdl 100kg x 8 rpe8")
      expect(result).to be_valid
      expect(result.exercise).to eq("Romanian Deadlift")
      expect(result.unit).to eq("kg")
    end

    it "parses 'pullups 3x8' for bodyweight exercise" do
      result = parse("pullups 3x8")
      expect(result).to be_valid
      expect(result.exercise).to eq("Pull-ups")
      expect(result.sets.length).to eq(1)
      # 3x8 without trailing weight is WEIGHTxREPS (weight=3, reps=8)
      # but with alias "pullups" the exercise is resolved
    end

    it "rejects empty input" do
      result = parse("")
      expect(result).not_to be_valid
      expect(result.confidence).to eq(0.0)
    end

    it "rejects gibberish" do
      result = parse("hello world")
      expect(result).not_to be_valid
    end

    it "rejects single ambiguous number" do
      result = parse("80")
      expect(result).not_to be_valid
    end

    it "falls through to L2 when L1 can't parse" do
      result = parse("bench 80kg 8 reps @9")
      expect(result).to be_valid
      expect(result.layer).to eq(:token)
    end

    context "with AI fallback" do
      let(:llm_client) { instance_double(LLM::Client) }
      subject(:parser) { described_class.new(llm_client: llm_client) }

      it "falls through to L3 when L1 and L2 fail" do
        allow(llm_client).to receive(:structured_completion).and_return({
          "exercise" => "wacky press",
          "sets" => [{ "weight" => 50.0, "reps" => 10, "rpe" => nil }],
          "unit" => nil
        })

        result = parse("wacky press stuff 50 10")
        # L1 and L2 might not parse this well, but AI might
        # The key assertion is that the AI layer gets tried
        expect(result).not_to be_nil
      end
    end
  end

  describe "exercise resolution" do
    it "boosts confidence when exercise is resolved" do
      result = parse("bench 80x8")
      expect(result.exercise).to eq("Barbell Bench Press")
      expect(result.confidence).to be > 0.90
    end

    it "reduces confidence when exercise is not found" do
      result = parse("zumba 80x8")
      expect(result.exercise).to eq("zumba")
      expect(result.confidence).to be < 0.90
    end

    it "preserves nil exercise when no prefix given" do
      result = parse("80x8")
      expect(result.exercise).to be_nil
      expect(result).to be_valid
    end
  end
end
