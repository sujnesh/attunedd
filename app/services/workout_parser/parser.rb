module WorkoutParser
  class Parser
    def initialize(user: nil, llm_client: nil)
      @user = user
      @llm_client = llm_client
      @exercise_matcher = ExerciseMatcher.new(user: user)
      @regex_parser = RegexParser.new
      @token_parser = TokenParser.new
      @ai_parser = llm_client ? AiParser.new(llm_client: llm_client) : nil
    end

    def call(input)
      return rejected_result(input) if input.blank?

      # L1: Regex
      result = @regex_parser.call(input)
      result = resolve_exercise(result) if result
      return result if result&.valid?

      # L2: Token
      result = @token_parser.call(input)
      result = resolve_exercise(result) if result
      return result if result&.valid?

      # L3: AI (only if client is configured)
      if @ai_parser
        result = @ai_parser.call(input)
        result = resolve_exercise(result) if result
        return result if result&.valid?
      end

      # Nothing worked — return rejected result
      result || rejected_result(input)
    end

    private

    def resolve_exercise(result)
      return result unless result&.exercise

      canonical_name, match_confidence = @exercise_matcher.match(result.exercise)

      if canonical_name
        # Boost confidence for resolved exercises
        new_confidence = [result.confidence + 0.03, 1.0].min

        Result.new(
          exercise: canonical_name,
          sets: result.sets,
          unit: result.unit,
          confidence: new_confidence,
          layer: result.layer,
          raw_input: result.raw_input
        )
      elsif match_confidence == 0.0
        # Exercise not matched — reduce confidence
        new_confidence = result.confidence - 0.10

        Result.new(
          exercise: result.exercise,
          sets: result.sets,
          unit: result.unit,
          confidence: new_confidence,
          layer: result.layer,
          raw_input: result.raw_input
        )
      else
        result
      end
    end

    def rejected_result(input)
      Result.new(
        exercise: nil,
        sets: [],
        unit: nil,
        confidence: 0.0,
        layer: nil,
        raw_input: input.to_s.strip
      )
    end
  end
end
