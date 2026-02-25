require "rails_helper"

RSpec.describe WorkoutParser::AiParser do
  let(:llm_client) { instance_double(LLM::Client) }
  subject(:parser) { described_class.new(llm_client: llm_client) }

  def parse(input)
    parser.call(input)
  end

  it "parses a valid LLM response" do
    allow(llm_client).to receive(:structured_completion).and_return({
      "exercise" => "bench press",
      "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => 9.0 }],
      "unit" => "kg"
    })

    result = parse("bench 80kg x 8 @9")
    expect(result.exercise).to eq("bench press")
    expect(result.sets.first.weight).to eq(80.0)
    expect(result.sets.first.reps).to eq(8)
    expect(result.sets.first.rpe).to eq(9.0)
    expect(result.unit).to eq("kg")
    expect(result.confidence).to eq(0.80)
    expect(result.layer).to eq(:ai)
  end

  it "returns nil when LLM returns empty sets" do
    allow(llm_client).to receive(:structured_completion).and_return({
      "exercise" => nil,
      "sets" => [],
      "unit" => nil
    })

    expect(parse("gibberish")).to be_nil
  end

  it "returns nil on LLM::ParseError" do
    allow(llm_client).to receive(:structured_completion).and_raise(LLM::ParseError, "bad json")
    expect(parse("something")).to be_nil
  end

  it "returns nil on LLM::ConfigurationError" do
    allow(llm_client).to receive(:structured_completion).and_raise(LLM::ConfigurationError, "no key")
    expect(parse("something")).to be_nil
  end

  it "reduces confidence for suspicious values" do
    allow(llm_client).to receive(:structured_completion).and_return({
      "exercise" => "squat",
      "sets" => [{ "weight" => 2000.0, "reps" => 5, "rpe" => nil }],
      "unit" => nil
    })

    result = parse("squat 2000x5")
    expect(result.confidence).to eq(0.60)
  end
end
