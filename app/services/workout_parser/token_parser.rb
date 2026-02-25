module WorkoutParser
  class TokenParser
    KEYWORDS = %w[x for sets set reps rep did hit got].to_set.freeze
    UNIT_WORDS = %w[kg kgs kilo kilos lb lbs pound pounds].to_set.freeze
    RPE_TRIGGERS = %w[rpe @].to_set.freeze

    MAX_PLAUSIBLE_REPS = 100
    MAX_PLAUSIBLE_WEIGHT = 1000
    WEIGHT_THRESHOLD = 20 # Numbers above this are likely weight

    def call(input)
      return nil if input.blank?

      raw = input.strip
      tokens = tokenize(raw)

      return nil if tokens.none? { |t| t[:type] == :number }

      weight = nil
      reps = nil
      rpe = nil
      unit = nil
      set_count = nil
      exercise_words = []

      i = 0
      while i < tokens.length
        token = tokens[i]
        prev = i > 0 ? tokens[i - 1] : nil
        nxt = i < tokens.length - 1 ? tokens[i + 1] : nil

        case token[:type]
        when :rpe_trigger
          # Next number is RPE
          if nxt && nxt[:type] == :number
            rpe = nxt[:value].to_f
            i += 2
            next
          end
        when :number
          num = token[:value].to_f

          # Check if this is RPE (after @ or "rpe")
          if prev && prev[:type] == :rpe_trigger
            rpe = num
            i += 1
            next
          end

          # Check if followed by unit → weight
          if nxt && nxt[:type] == :unit
            weight = num
            unit = normalize_unit(nxt[:raw])
            i += 2
            next
          end

          # Check if followed by "x" keyword → set_count x reps
          if nxt && nxt[:type] == :keyword && nxt[:raw].downcase == "x"
            after_x = i + 2 < tokens.length ? tokens[i + 2] : nil
            if after_x && after_x[:type] == :number
              set_count = num.to_i
              reps = after_x[:value].to_i
              i += 3
              next
            end
          end

          # Check if preceded by "x" → this is reps (in WxR pattern)
          if prev && prev[:type] == :keyword && prev[:raw].downcase == "x"
            reps = num.to_i
            i += 1
            next
          end

          # Check if followed by "reps"/"rep" → reps
          if nxt && nxt[:type] == :keyword && nxt[:raw].downcase.match?(/\Areps?\z/)
            reps = num.to_i
            i += 2
            next
          end

          # Check if preceded by "for" → reps
          if prev && prev[:type] == :keyword && prev[:raw].downcase == "for"
            reps = num.to_i
            i += 1
            next
          end

          # Check if followed by "sets"/"set" → set_count
          if nxt && nxt[:type] == :keyword && nxt[:raw].downcase.match?(/\Asets?\z/)
            set_count = num.to_i
            i += 2
            next
          end

          # Heuristic: large number → weight, small → reps
          if weight.nil? && num > WEIGHT_THRESHOLD
            weight = num
          elsif reps.nil? && num <= WEIGHT_THRESHOLD && num > 0
            reps = num.to_i
          elsif weight.nil?
            weight = num
          end
        when :exercise_word
          exercise_words << token[:raw]
        end

        i += 1
      end

      # Must have at least reps to be useful
      return nil unless reps && reps > 0

      # Ambiguous single number case
      if weight.nil? && tokens.count { |t| t[:type] == :number } == 1
        return nil
      end

      # Validate plausibility
      confidence = 0.80
      if reps > MAX_PLAUSIBLE_REPS || (weight && weight > MAX_PLAUSIBLE_WEIGHT)
        confidence = 0.60
      end

      # Lower confidence if we used heuristic number assignment
      if weight && reps && tokens.none? { |t| t[:type] == :keyword }
        confidence = 0.70
      end

      set_count ||= 1
      sets = Array.new(set_count) do |idx|
        SetData.new(weight: weight, reps: reps, rpe: (idx == 0) ? rpe : nil)
      end

      exercise_raw = exercise_words.any? ? exercise_words.join(" ") : nil

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :token,
        raw_input: input.strip
      )
    end

    private

    def tokenize(input)
      tokens = []
      # Split on whitespace and punctuation, keeping delimiters
      parts = input.scan(/[@]|[\w.]+|[,]/)

      parts.each do |part|
        downcased = part.downcase

        # Handle combined number+unit tokens like "80kg", "100lbs"
        if (match = part.match(/\A(\d+(?:\.\d+)?)(kg|kgs|kilos?|lb|lbs|pounds?)\z/i))
          tokens << { type: :number, raw: match[1], value: match[1].to_f }
          tokens << { type: :unit, raw: match[2], value: nil }
        elsif RPE_TRIGGERS.include?(downcased)
          tokens << { type: :rpe_trigger, raw: part, value: nil }
        elsif part.match?(/\A\d+(?:\.\d+)?\z/)
          tokens << { type: :number, raw: part, value: part.to_f }
        elsif UNIT_WORDS.include?(downcased)
          tokens << { type: :unit, raw: part, value: nil }
        elsif KEYWORDS.include?(downcased)
          tokens << { type: :keyword, raw: part, value: nil }
        elsif part == ","
          # skip commas
        else
          tokens << { type: :exercise_word, raw: part, value: nil }
        end
      end

      tokens
    end

    def normalize_unit(raw)
      case raw.downcase
      when "kg", "kgs", "kilo", "kilos"
        "kg"
      when "lb", "lbs", "pound", "pounds"
        "lb"
      end
    end
  end
end
