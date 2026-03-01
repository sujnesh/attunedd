module LLM
  class ConfigurationError < StandardError; end

  class Client
    MODEL = "gpt-4o-mini"

    def self.build
      if ENV["LLM_PROVIDER"] == "hugging_face"
        HuggingFaceClient.new
      else
        new
      end
    end

    def initialize(api_key: ENV.fetch("OPENAI_API_KEY", nil))
      raise ConfigurationError, "OPENAI_API_KEY is not set" if api_key.blank?
      @client = OpenAI::Client.new(access_token: api_key)
    end

    def structured_completion(system_prompt:, user_prompt:, response_format:)
      response = @client.chat(
        parameters: {
          model: MODEL,
          messages: [
            { role: "system", content: system_prompt },
            { role: "user", content: user_prompt }
          ],
          temperature: 0.1,
          max_tokens: 2000,
          response_format: response_format
        }
      )

      content = response.dig("choices", 0, "message", "content")
      raise LLM::ParseError, "Empty response from LLM" if content.blank?

      JSON.parse(content)
    rescue JSON::ParserError => e
      raise LLM::ParseError, "Invalid JSON from LLM: #{e.message}"
    end
  end
end
