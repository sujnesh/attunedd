require "rails_helper"

RSpec.describe WorkoutParser::TokenParser do
  subject(:parser) { described_class.new }

  def parse(input)
    parser.call(input)
  end

  it "parses 'bench 80kg 8 reps'" do
    result = parse("bench 80kg 8 reps")
    expect(result).not_to be_nil
    expect(result.sets.first.weight).to eq(80.0)
    expect(result.sets.first.reps).to eq(8)
    expect(result.unit).to eq("kg")
    expect(result.layer).to eq(:token)
  end

  it "parses '3 sets 10 reps 60kg'" do
    result = parse("3 sets 10 reps 60kg")
    expect(result.sets.length).to eq(3)
    expect(result.sets.first.reps).to eq(10)
    expect(result.sets.first.weight).to eq(60.0)
  end

  it "parses input with RPE '80kg 8 reps @9'" do
    result = parse("80kg 8 reps @9")
    expect(result.sets.first.rpe).to eq(9.0)
  end

  it "returns nil for empty input" do
    expect(parse("")).to be_nil
  end

  it "returns nil for single ambiguous number" do
    expect(parse("80")).to be_nil
  end

  it "returns nil for text-only input" do
    expect(parse("just a note")).to be_nil
  end

  it "uses heuristic for unmarked numbers" do
    result = parse("bench 100 8")
    expect(result).not_to be_nil
    expect(result.sets.first.weight).to eq(100.0)
    expect(result.sets.first.reps).to eq(8)
    expect(result.confidence).to be <= 0.80
  end

  it "handles 'did 5 reps 80lbs'" do
    result = parse("did 5 reps 80lbs")
    expect(result.sets.first.reps).to eq(5)
    expect(result.sets.first.weight).to eq(80.0)
    expect(result.unit).to eq("lb")
  end
end
