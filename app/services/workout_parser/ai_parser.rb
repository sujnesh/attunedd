module WorkoutParser
  class AiParser
    SYSTEM_PROMPT = <<~PROMPT
      You are a workout set parser. Extract structured data from natural language workout descriptions.
      Output ONLY a JSON object. No markdown, no code blocks, no explanation.

      Rules:
      - Only extract numbers explicitly stated in the input
      - Never invent or assume values not present
      - Return the exercise name exactly as written by the user
      - If you cannot determine weight or reps, set them to null
      - RPE is optional; only include if explicitly stated
      - "x" or "\u00d7" separates weight and reps (e.g. "80x8" = weight 80, reps 8)
      - "@" precedes RPE (e.g. "@7" = RPE 7)

      JSON schema: {"exercise": string|null, "sets": [{"weight": number|null, "reps": integer|null, "rpe": number|null}], "unit": "kg"|"lb"|null}
    PROMPT

    RESPONSE_FORMAT = {
      type: "json_schema",
      json_schema: {
        name: "workout_set",
        strict: true,
        schema: {
          type: "object",
          properties: {
            exercise: { type: ["string", "null"], description: "Exercise name as written" },
            sets: {
              type: "array",
              items: {
                type: "object",
                properties: {
                  weight: { type: ["number", "null"] },
                  reps: { type: ["integer", "null"] },
                  rpe: { type: ["number", "null"] }
                },
                required: %w[weight reps rpe],
                additionalProperties: false
              }
            },
            unit: { type: ["string", "null"], enum: ["kg", "lb", nil] }
          },
          required: %w[exercise sets unit],
          additionalProperties: false
        }
      }
    }.freeze

    def initialize(llm_client:)
      @llm_client = llm_client
    end

    def call(input)
      return nil if input.blank?

      raw = input.strip
      response = @llm_client.structured_completion(
        system_prompt: SYSTEM_PROMPT,
        user_prompt: raw,
        response_format: RESPONSE_FORMAT
      )

      parse_response(response, raw)
    rescue LLM::ParseError, LLM::ConfigurationError => _e
      nil
    end

    private

    def parse_response(data, raw)
      return nil unless data.is_a?(Hash) && data["sets"].is_a?(Array) && data["sets"].any?

      sets = data["sets"].filter_map do |s|
        reps = s["reps"]
        next nil unless reps&.positive?

        SetData.new(
          weight: s["weight"]&.to_f,
          reps: reps.to_i,
          rpe: s["rpe"]&.to_f
        )
      end

      return nil if sets.empty?

      # Determine confidence based on completeness
      all_fields = sets.all? { |s| s.weight && s.reps }
      confidence = all_fields ? 0.80 : 0.75

      # Flag suspicious values
      if sets.any? { |s| (s.reps && s.reps > 100) || (s.weight && s.weight > 1000) }
        confidence = 0.60
      end

      Result.new(
        exercise: data["exercise"],
        sets: sets,
        unit: data["unit"],
        confidence: confidence,
        layer: :ai,
        raw_input: raw
      )
    end
  end
end
