class AiParseFallbackService
  class AiParseError < StandardError; end
  class MissingApiKeyError < StandardError; end

  DEFAULT_MODEL = "gpt-4o-mini"
  TEMPERATURE   = 0
  MAX_TOKENS    = 400
  TIMEOUT       = 5

  ParsedWorkout  = Data.define(:exercises)
  ParsedExercise = Data.define(:name, :sets)
  ParsedSet      = Data.define(:weight, :reps, :rpe)

  SYSTEM_PROMPT = <<~PROMPT
    You are a workout set parser. Extract structured data from natural language workout descriptions.

    Rules:
    - Only extract numbers explicitly stated in the input
    - Never invent or assume values not present
    - Return exercise names exactly as written by the user
    - If you cannot determine weight or reps, set them to null
    - RPE is optional; only include if explicitly stated
    - Support multiple exercises if present in the input

    Return valid JSON matching the schema exactly.
  PROMPT

  RESPONSE_FORMAT = {
    type: "json_schema",
    json_schema: {
      name: "workout_exercises",
      strict: true,
      schema: {
        type: "object",
        properties: {
          exercises: {
            type: "array",
            items: {
              type: "object",
              properties: {
                name: { type: %w[string null], description: "Exercise name as written" },
                sets: {
                  type: "array",
                  items: {
                    type: "object",
                    properties: {
                      weight: { type: %w[number null] },
                      reps: { type: %w[integer null] },
                      rpe: { type: %w[number null] }
                    },
                    required: %w[weight reps rpe],
                    additionalProperties: false
                  }
                }
              },
              required: %w[name sets],
              additionalProperties: false
            }
          }
        },
        required: %w[exercises],
        additionalProperties: false
      }
    }
  }.freeze

  def initialize(raw_text, openai_client: nil, api_key: ENV.fetch("OPENAI_API_KEY", nil))
    @raw_text = raw_text
    @api_key = api_key
    @openai_client = openai_client
  end

  def call
    raise MissingApiKeyError, "OPENAI_API_KEY is not set" if @api_key.blank?

    sanitized = sanitize_input(@raw_text)
    raise AiParseError, "Input is blank after sanitization" if sanitized.blank?

    response = request_completion(sanitized)
    parsed_workout = parse_response(response)
    build_result(parsed_workout, sanitized)
  end

  private

  def sanitize_input(text)
    return "" if text.nil?

    sanitized = Rails::HTML::FullSanitizer.new.sanitize(text)
    sanitized.gsub(/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/, "").strip
  end

  def request_completion(sanitized_text)
    client = @openai_client || OpenAI::Client.new(access_token: @api_key, request_timeout: TIMEOUT)
    model = ENV.fetch("ATTUNEDD_LLM_MODEL", DEFAULT_MODEL)

    response = client.chat(
      parameters: {
        model: model,
        messages: [
          { role: "system", content: SYSTEM_PROMPT },
          { role: "user", content: sanitized_text }
        ],
        temperature: TEMPERATURE,
        max_tokens: MAX_TOKENS,
        response_format: RESPONSE_FORMAT
      }
    )

    content = response.dig("choices", 0, "message", "content")
    raise AiParseError, "Empty response from LLM" if content.blank?

    JSON.parse(content)
  rescue JSON::ParserError => e
    raise AiParseError, "Invalid JSON from LLM: #{e.message}"
  rescue Faraday::TimeoutError
    raise AiParseError, "LLM request timed out"
  rescue Faraday::Error => e
    raise AiParseError, "LLM request failed: #{e.message}"
  end

  def parse_response(data)
    raise AiParseError, "Invalid response structure" unless data.is_a?(Hash)
    raise AiParseError, "Missing 'exercises' key" unless data.key?("exercises")
    raise AiParseError, "Exercises must be an array" unless data["exercises"].is_a?(Array)
    raise AiParseError, "No exercises returned" if data["exercises"].empty?

    exercises = data["exercises"].map do |ex|
      raise AiParseError, "Invalid exercise structure" unless ex.is_a?(Hash) && ex["sets"].is_a?(Array)

      sets = ex["sets"].map do |s|
        ParsedSet.new(
          weight: s["weight"]&.to_f,
          reps: s["reps"]&.to_i,
          rpe: s["rpe"]&.to_f
        )
      end

      ParsedExercise.new(name: ex["name"], sets: sets)
    end

    ParsedWorkout.new(exercises: exercises)
  end

  def build_result(parsed_workout, raw_input)
    exercise = parsed_workout.exercises.first

    sets = exercise.sets.filter_map do |s|
      next nil unless s.reps&.positive?

      WorkoutParser::SetData.new(
        weight: s.weight,
        reps: s.reps,
        rpe: s.rpe
      )
    end

    raise AiParseError, "No valid sets parsed" if sets.empty?

    all_fields = sets.all? { |s| s.weight && s.reps }
    confidence = all_fields ? 0.80 : 0.75

    if sets.any? { |s| (s.reps && s.reps > 100) || (s.weight && s.weight > 1000) }
      confidence = 0.60
    end

    WorkoutParser::Result.new(
      exercise: exercise.name,
      sets: sets,
      unit: nil,
      confidence: confidence,
      layer: :ai_fallback,
      raw_input: raw_input
    )
  end
end
