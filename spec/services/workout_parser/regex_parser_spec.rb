require "rails_helper"

RSpec.describe WorkoutParser::RegexParser do
  subject(:parser) { described_class.new }

  def parse(input)
    parser.call(input)
  end

  describe "WEIGHTxREPS notation" do
    it "parses '80x8'" do
      result = parse("80x8")
      expect(result.sets.length).to eq(1)
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
      expect(result.confidence).to be >= 0.90
      expect(result.layer).to eq(:regex)
    end

    it "parses '80 x 8' with spaces" do
      result = parse("80 x 8")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
    end

    it "parses '80x8,8,6' multi-set" do
      result = parse("80x8,8,6")
      expect(result.sets.length).to eq(3)
      expect(result.sets.map(&:weight)).to all(eq(80.0))
      expect(result.sets.map(&:reps)).to eq([8, 8, 6])
      expect(result.confidence).to be >= 0.92
    end

    it "parses '80 x 8, 8, 6' with spaces" do
      result = parse("80 x 8, 8, 6")
      expect(result.sets.length).to eq(3)
      expect(result.sets.map(&:reps)).to eq([8, 8, 6])
    end

    it "parses '82.5x6' with decimal weight" do
      result = parse("82.5x6")
      expect(result.sets.first.weight).to eq(82.5)
      expect(result.sets.first.reps).to eq(6)
    end

    it "parses '80X8' case insensitive" do
      result = parse("80X8")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
    end
  end

  describe "alternative notations" do
    it "parses '80 for 8'" do
      result = parse("80 for 8")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
    end

    it "parses '3x8 80kg'" do
      result = parse("3x8 80kg")
      expect(result.sets.length).to eq(3)
      expect(result.sets.first.reps).to eq(8)
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.unit).to eq("kg")
    end

    it "parses '8 reps 80kg'" do
      result = parse("8 reps 80kg")
      expect(result.sets.first.reps).to eq(8)
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.unit).to eq("kg")
    end

    it "parses 'did 3 reps 100kg'" do
      result = parse("did 3 reps 100kg")
      expect(result.sets.first.reps).to eq(3)
      expect(result.sets.first.weight).to eq(100.0)
      expect(result.unit).to eq("kg")
    end

    it "parses '3 sets 12 reps 50kg'" do
      result = parse("3 sets 12 reps 50kg")
      expect(result.sets.length).to eq(3)
      expect(result.sets.first.reps).to eq(12)
      expect(result.sets.first.weight).to eq(50.0)
      expect(result.unit).to eq("kg")
    end
  end

  describe "RPE extraction" do
    it "parses '80x8 rpe9'" do
      result = parse("80x8 rpe9")
      expect(result.sets.first.rpe).to eq(9.0)
    end

    it "parses '80x8 @9'" do
      result = parse("80x8 @9")
      expect(result.sets.first.rpe).to eq(9.0)
    end

    it "parses '80x8 @ 9.5'" do
      result = parse("80x8 @ 9.5")
      expect(result.sets.first.rpe).to eq(9.5)
    end

    it "parses '60kg x 10 @8'" do
      result = parse("60kg x 10 @8")
      expect(result.sets.first.weight).to eq(60.0)
      expect(result.sets.first.reps).to eq(10)
      expect(result.sets.first.rpe).to eq(8.0)
      expect(result.unit).to eq("kg")
    end

    it "applies RPE only to first set in multi-set" do
      result = parse("80x8,8,6 @9")
      expect(result.sets[0].rpe).to eq(9.0)
      expect(result.sets[1].rpe).to be_nil
      expect(result.sets[2].rpe).to be_nil
    end
  end

  describe "exercise prefix extraction" do
    it "parses 'bench 80x8'" do
      result = parse("bench 80x8")
      expect(result.exercise).to eq("bench")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
    end

    it "parses 'bench press 80 for 8'" do
      result = parse("bench press 80 for 8")
      expect(result.exercise).to eq("bench press")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
    end

    it "parses 'lat pulldown 3 sets 12 reps 50kg'" do
      result = parse("lat pulldown 3 sets 12 reps 50kg")
      expect(result.exercise).to eq("lat pulldown")
      expect(result.sets.length).to eq(3)
    end
  end

  describe "unit detection" do
    it "detects lbs in '100lbs x 5'" do
      result = parse("100lbs x 5")
      expect(result.unit).to eq("lb")
    end

    it "detects kg in '80kg x 8'" do
      result = parse("80kg x 8")
      expect(result.unit).to eq("kg")
    end

    it "returns nil unit for '80x8'" do
      result = parse("80x8")
      expect(result.unit).to be_nil
    end

    it "detects pounds in '60 pounds for 10'" do
      result = parse("60 pounds for 10")
      expect(result.unit).to eq("lb")
    end

    it "detects kilos in '80 kilos x 5'" do
      result = parse("80 kilos x 5")
      expect(result.unit).to eq("kg")
    end
  end

  describe "edge cases" do
    it "returns nil for empty string" do
      expect(parse("")).to be_nil
    end

    it "returns nil for nil input" do
      expect(parse(nil)).to be_nil
    end

    it "returns nil for text with no numbers" do
      expect(parse("hello world")).to be_nil
    end

    it "returns nil for single ambiguous number '80'" do
      expect(parse("80")).to be_nil
    end

    it "rejects implausible reps '80x500'" do
      result = parse("80x500")
      expect(result.confidence).to be < 0.75
      expect(result).not_to be_valid
    end
  end
end
