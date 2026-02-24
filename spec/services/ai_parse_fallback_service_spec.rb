require "rails_helper"

RSpec.describe AiParseFallbackService do
  let(:openai_client) { instance_double(OpenAI::Client) }
  let(:api_key) { "sk-test-key" }

  subject(:service) { described_class.new(raw_text, openai_client: openai_client, api_key: api_key) }

  def stub_llm_response(data)
    allow(openai_client).to receive(:chat).and_return(
      { "choices" => [{ "message" => { "content" => JSON.generate(data) } }] }
    )
  end

  # --- Happy path ---

  describe "happy path" do
    let(:raw_text) { "bench 80 for 8 @9" }

    it "parses a valid single-exercise response" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => 9.0 }]
        }]
      })

      result = service.call
      expect(result).to be_a(WorkoutParser::Result)
      expect(result.exercise).to eq("bench")
      expect(result.sets.first.weight).to eq(80.0)
      expect(result.sets.first.reps).to eq(8)
      expect(result.sets.first.rpe).to eq(9.0)
    end

    it "handles multiple sets for one exercise" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [
            { "weight" => 80.0, "reps" => 8, "rpe" => nil },
            { "weight" => 80.0, "reps" => 6, "rpe" => nil }
          ]
        }]
      })

      result = service.call
      expect(result.sets.length).to eq(2)
      expect(result.sets.map(&:reps)).to eq([8, 6])
    end

    it "uses the first exercise from a multi-exercise response" do
      stub_llm_response({
        "exercises" => [
          { "name" => "bench", "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }] },
          { "name" => "squat", "sets" => [{ "weight" => 100.0, "reps" => 5, "rpe" => nil }] }
        ]
      })

      result = service.call
      expect(result.exercise).to eq("bench")
    end

    it "always returns unit as nil" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      result = service.call
      expect(result.unit).to be_nil
    end

    context "with ambiguous natural language input" do
      let(:raw_text) { "uh bench maybe like 80 for 8 then 6?" }

      it "returns a structured result with correct sets" do
        stub_llm_response({
          "exercises" => [{
            "name" => "bench",
            "sets" => [
              { "weight" => 80.0, "reps" => 8, "rpe" => nil },
              { "weight" => 80.0, "reps" => 6, "rpe" => nil }
            ]
          }]
        })

        result = service.call
        expect(result.exercise).to eq("bench")
        expect(result.sets.length).to eq(2)
        expect(result.sets.map(&:reps)).to eq([8, 6])
      end
    end
  end

  # --- Confidence scoring ---

  describe "confidence scoring" do
    let(:raw_text) { "bench 80 for 8" }

    it "returns 0.80 when all fields are present" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      expect(service.call.confidence).to eq(0.80)
    end

    it "returns 0.75 when weight is nil on some sets" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => nil, "reps" => 8, "rpe" => nil }]
        }]
      })

      expect(service.call.confidence).to eq(0.75)
    end

    it "returns 0.60 for suspicious values" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 150, "rpe" => nil }]
        }]
      })

      expect(service.call.confidence).to eq(0.60)
    end
  end

  # --- AiParseError cases ---

  describe "AiParseError cases" do
    let(:raw_text) { "bench 80 for 8" }

    it "raises on empty LLM response" do
      allow(openai_client).to receive(:chat).and_return(
        { "choices" => [{ "message" => { "content" => "" } }] }
      )

      expect { service.call }.to raise_error(described_class::AiParseError, /Empty response/)
    end

    it "raises on invalid JSON from LLM" do
      allow(openai_client).to receive(:chat).and_return(
        { "choices" => [{ "message" => { "content" => "not json" } }] }
      )

      expect { service.call }.to raise_error(described_class::AiParseError, /Invalid JSON/)
    end

    it "raises when 'exercises' key is missing" do
      stub_llm_response({ "data" => [] })

      expect { service.call }.to raise_error(described_class::AiParseError, /Missing 'exercises' key/)
    end

    it "raises when 'exercises' is not an array" do
      stub_llm_response({ "exercises" => "not an array" })

      expect { service.call }.to raise_error(described_class::AiParseError, /Exercises must be an array/)
    end

    it "raises when exercises array is empty" do
      stub_llm_response({ "exercises" => [] })

      expect { service.call }.to raise_error(described_class::AiParseError, /No exercises returned/)
    end

    it "raises when all sets have non-positive reps" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [
            { "weight" => 80.0, "reps" => 0, "rpe" => nil },
            { "weight" => 80.0, "reps" => -1, "rpe" => nil }
          ]
        }]
      })

      expect { service.call }.to raise_error(described_class::AiParseError, /No valid sets parsed/)
    end

    it "raises on timeout" do
      allow(openai_client).to receive(:chat).and_raise(Faraday::TimeoutError)

      expect { service.call }.to raise_error(described_class::AiParseError, /LLM request timed out/)
    end

    it "raises on network error" do
      allow(openai_client).to receive(:chat).and_raise(Faraday::ConnectionFailed, "connection refused")

      expect { service.call }.to raise_error(described_class::AiParseError, /LLM request failed/)
    end
  end

  # --- MissingApiKeyError ---

  describe "MissingApiKeyError" do
    let(:raw_text) { "bench 80 for 8" }

    it "raises when api_key is nil" do
      service = described_class.new(raw_text, openai_client: openai_client, api_key: nil)
      expect { service.call }.to raise_error(described_class::MissingApiKeyError)
    end

    it "raises when api_key is empty string" do
      service = described_class.new(raw_text, openai_client: openai_client, api_key: "")
      expect { service.call }.to raise_error(described_class::MissingApiKeyError)
    end
  end

  # --- Input sanitization ---

  describe "input sanitization" do
    it "strips HTML and script tags before sending to LLM" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      service = described_class.new(
        '<b>bench</b> <em>80</em> for 8',
        openai_client: openai_client, api_key: api_key
      )
      service.call

      expect(openai_client).to have_received(:chat).with(
        parameters: hash_including(
          messages: include(
            hash_including(role: "user", content: "bench 80 for 8")
          )
        )
      )
    end

    it "strips control chars but preserves newlines and tabs" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      service = described_class.new(
        "bench\t80\nfor 8\x00\x01",
        openai_client: openai_client, api_key: api_key
      )
      service.call

      expect(openai_client).to have_received(:chat).with(
        parameters: hash_including(
          messages: [
            { role: "system", content: described_class::SYSTEM_PROMPT },
            { role: "user", content: "bench\t80\nfor 8" }
          ]
        )
      )
    end

    it "raises AiParseError when input is blank after sanitization" do
      service = described_class.new("   ", openai_client: openai_client, api_key: api_key)
      expect { service.call }.to raise_error(described_class::AiParseError, /blank after sanitization/)
    end
  end

  # --- Model configuration ---

  describe "model configuration" do
    let(:raw_text) { "bench 80 for 8" }

    it "uses default model when ENV is not set" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      original = ENV["ATTUNEDD_LLM_MODEL"]
      ENV.delete("ATTUNEDD_LLM_MODEL")
      begin
        service.call
      ensure
        original ? ENV["ATTUNEDD_LLM_MODEL"] = original : ENV.delete("ATTUNEDD_LLM_MODEL")
      end

      expect(openai_client).to have_received(:chat).with(
        parameters: hash_including(model: "gpt-4o-mini")
      )
    end

    it "uses custom model from ENV" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      original = ENV["ATTUNEDD_LLM_MODEL"]
      ENV["ATTUNEDD_LLM_MODEL"] = "gpt-4o"
      begin
        service.call
      ensure
        original ? ENV["ATTUNEDD_LLM_MODEL"] = original : ENV.delete("ATTUNEDD_LLM_MODEL")
      end

      expect(openai_client).to have_received(:chat).with(
        parameters: hash_including(model: "gpt-4o")
      )
    end
  end

  # --- Edge cases + return type ---

  describe "edge cases and return type" do
    let(:raw_text) { "bench 80 for 8" }

    it "filters out sets with nil reps" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [
            { "weight" => 80.0, "reps" => 8, "rpe" => nil },
            { "weight" => 80.0, "reps" => nil, "rpe" => nil }
          ]
        }]
      })

      result = service.call
      expect(result.sets.length).to eq(1)
      expect(result.sets.first.reps).to eq(8)
    end

    it "handles RPE values" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => 8.5 }]
        }]
      })

      result = service.call
      expect(result.sets.first.rpe).to eq(8.5)
    end

    it "returns WorkoutParser::Result with layer :ai_fallback" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      result = service.call
      expect(result).to be_a(WorkoutParser::Result)
      expect(result.layer).to eq(:ai_fallback)
    end

    it "sets raw_input to sanitized text" do
      stub_llm_response({
        "exercises" => [{
          "name" => "bench",
          "sets" => [{ "weight" => 80.0, "reps" => 8, "rpe" => nil }]
        }]
      })

      service = described_class.new(
        "  bench 80 for 8  ",
        openai_client: openai_client, api_key: api_key
      )
      result = service.call
      expect(result.raw_input).to eq("bench 80 for 8")
    end
  end
end
