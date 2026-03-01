require "net/http"
require "json"
require "uri"

module LLM
  class HuggingFaceClient
    MODEL_URL = "https://api-inference.huggingface.co/models/Qwen/Qwen2.5-1.5B-Instruct"
    COLD_START_TIMEOUT = 30
    REQUEST_TIMEOUT = 60

    def initialize(api_key: ENV.fetch("HF_API_KEY", nil))
      raise ConfigurationError, "HF_API_KEY is not set" if api_key.blank?
      @api_key = api_key
    end

    def structured_completion(system_prompt:, user_prompt:, response_format: nil)
      json_system = "You MUST respond with valid JSON only. No explanation text. No markdown. No code blocks. Return ONLY a JSON object.\n\n#{system_prompt}"

      body = {
        inputs: "#{json_system}\n\nUser: #{user_prompt}\n\nAssistant:",
        parameters: {
          max_new_tokens: 1200,
          temperature: 0.2,
          return_full_text: false
        }
      }

      content = post_with_retry(body)
      raise LLM::ParseError, "Empty response from HuggingFace" if content.blank?

      # HF may return text with leading/trailing noise — extract JSON
      json_str = extract_json(content)
      JSON.parse(json_str)
    rescue JSON::ParserError => e
      raise LLM::ParseError, "Invalid JSON from HuggingFace: #{e.message}"
    end

    private

    def post_with_retry(body)
      retries = 0
      begin
        post(body)
      rescue Net::ReadTimeout, Net::OpenTimeout => e
        retries += 1
        raise LLM::ParseError, "HuggingFace timeout: #{e.message}" if retries > 1
        retry
      end
    end

    def post(body)
      uri = URI(MODEL_URL)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.read_timeout = REQUEST_TIMEOUT
      http.open_timeout = COLD_START_TIMEOUT

      request = Net::HTTP::Post.new(uri.path)
      request["Authorization"] = "Bearer #{@api_key}"
      request["Content-Type"] = "application/json"
      request.body = body.to_json

      response = http.request(request)

      unless response.is_a?(Net::HTTPSuccess)
        raise LLM::ParseError, "HuggingFace API error #{response.code}: #{response.body}"
      end

      data = JSON.parse(response.body)

      if data.is_a?(Array) && data.first.is_a?(Hash)
        data.first["generated_text"]
      elsif data.is_a?(Hash) && data["error"]
        raise LLM::ParseError, "HuggingFace model error: #{data['error']}"
      else
        raise LLM::ParseError, "Unexpected HuggingFace response format"
      end
    end

    def extract_json(text)
      # Try to find JSON object in the response
      if (match = text.match(/\{.*\}/m))
        match[0]
      else
        text.strip
      end
    end
  end
end
