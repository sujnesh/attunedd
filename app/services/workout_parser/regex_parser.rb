module WorkoutParser
  class RegexParser
    # RPE pattern: "rpe9", "rpe 9", "@9", "@ 9.5"
    RPE_PATTERN = /(?:rpe\s*|@)\s*(\d+(?:\.\d+)?)/i

    # Unit extraction: "80kg", "100lbs", "60 pounds", "80 kilos"
    UNIT_PATTERN = /(\d+(?:\.\d+)?)\s*(kg|kgs|kilos?|lb|lbs|pounds?)/i

    # Core patterns in priority order (applied to the numeric part)
    # Pattern 1: WEIGHTxREPS_LIST — "80x8" or "80x8,8,6" or "80 x 8, 8, 6"
    WEIGHT_X_REPS = /\A(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\s*[xX×]\s*(\d+(?:\s*,\s*\d+)*)\z/

    # Pattern 2: SETSxREPS WEIGHT — "3x8 80kg" or "3x8 80"
    SETS_X_REPS_WEIGHT = /\A(\d+)\s*[xX×]\s*(\d+)\s+(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\z/

    # Pattern 3: WEIGHT for REPS — "80 for 8"
    WEIGHT_FOR_REPS = /\A(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\s+for\s+(\d+)\z/i

    # Pattern 4: SETS sets REPS reps WEIGHT — "3 sets 12 reps 50kg"
    SETS_REPS_WEIGHT = /\A(\d+)\s+sets?\s+(\d+)\s+reps?\s+(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\z/i

    # Pattern 5: REPS reps WEIGHT — "8 reps 80kg"
    REPS_WEIGHT = /\A(\d+)\s+reps?\s+(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\z/i

    # Pattern 6: KEYWORD REPS reps WEIGHT — "did 3 reps 100kg"
    KEYWORD_REPS_WEIGHT = /\A(?:did|hit|got)\s+(\d+)\s+reps?\s+(\d+(?:\.\d+)?)\s*(?:kg|kgs|kilos?|lb|lbs|pounds?)?\z/i

    MAX_PLAUSIBLE_REPS = 100
    MAX_PLAUSIBLE_WEIGHT = 1000

    def call(input)
      return nil if input.blank?

      raw = input.strip
      return nil if raw.empty?

      # Extract RPE (remove from string for main parsing)
      rpe = extract_rpe(raw)
      without_rpe = raw.gsub(RPE_PATTERN, "").strip

      # Extract unit
      unit = extract_unit(without_rpe)

      # Split into exercise prefix and numeric part
      exercise_raw, numeric_part = split_exercise_and_numeric(without_rpe)

      return nil if numeric_part.blank?

      # Try each pattern
      result = try_weight_x_reps(numeric_part, exercise_raw, rpe, unit, raw) ||
               try_sets_x_reps_weight(numeric_part, exercise_raw, rpe, unit, raw) ||
               try_weight_for_reps(numeric_part, exercise_raw, rpe, unit, raw) ||
               try_sets_reps_weight(numeric_part, exercise_raw, rpe, unit, raw) ||
               try_reps_weight(numeric_part, exercise_raw, rpe, unit, raw) ||
               try_keyword_reps_weight(numeric_part, exercise_raw, rpe, unit, raw)

      return nil unless result

      # Validate plausibility
      validate_result(result)
    end

    private

    def extract_rpe(input)
      match = input.match(RPE_PATTERN)
      match ? match[1].to_f : nil
    end

    def extract_unit(input)
      match = input.match(UNIT_PATTERN)
      return nil unless match

      raw_unit = match[2].downcase
      case raw_unit
      when "kg", "kgs", "kilo", "kilos"
        "kg"
      when "lb", "lbs", "pound", "pounds"
        "lb"
      end
    end

    def split_exercise_and_numeric(input)
      # Strip units from the string for boundary detection
      cleaned = input.gsub(/\b(?:kg|kgs|kilos?|lb|lbs|pounds?)\b/i, "").strip

      tokens = cleaned.split(/\s+/)

      # Find first token that starts with a digit — that's the numeric boundary
      boundary = tokens.index { |t| t.match?(/\A\d/) }

      if boundary.nil?
        # No numeric tokens at all
        return [input.strip, nil]
      end

      if boundary == 0
        # Entire input is numeric (no exercise prefix)
        # But check if the first word was a keyword like "did"
        original_tokens = input.split(/\s+/)
        if original_tokens.first&.match?(/\A(?:did|hit|got)\z/i)
          return [nil, input.strip]
        end
        return [nil, input.strip]
      end

      # Re-split original input to preserve units in numeric part
      original_tokens = input.split(/\s+/)
      exercise_part = original_tokens[0...boundary].join(" ")
      numeric_part = original_tokens[boundary..].join(" ")

      [exercise_part, numeric_part]
    end

    def try_weight_x_reps(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(WEIGHT_X_REPS)
      return nil unless match

      weight = match[1].to_f
      reps_list = match[2].split(/\s*,\s*/).map(&:to_i)

      sets = reps_list.map.with_index do |r, i|
        # Apply RPE only to the first set if present
        set_rpe = (i == 0) ? rpe : nil
        SetData.new(weight: weight, reps: r, rpe: set_rpe)
      end

      confidence = reps_list.length > 1 ? 0.92 : 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def try_sets_x_reps_weight(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(SETS_X_REPS_WEIGHT)
      return nil unless match

      set_count = match[1].to_i
      reps = match[2].to_i
      weight = match[3].to_f

      sets = Array.new(set_count) do |i|
        SetData.new(weight: weight, reps: reps, rpe: (i == 0) ? rpe : nil)
      end

      confidence = 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def try_weight_for_reps(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(WEIGHT_FOR_REPS)
      return nil unless match

      weight = match[1].to_f
      reps = match[2].to_i

      sets = [SetData.new(weight: weight, reps: reps, rpe: rpe)]

      confidence = 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def try_sets_reps_weight(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(SETS_REPS_WEIGHT)
      return nil unless match

      set_count = match[1].to_i
      reps = match[2].to_i
      weight = match[3].to_f

      sets = Array.new(set_count) do |i|
        SetData.new(weight: weight, reps: reps, rpe: (i == 0) ? rpe : nil)
      end

      confidence = 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def try_reps_weight(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(REPS_WEIGHT)
      return nil unless match

      reps = match[1].to_i
      weight = match[2].to_f

      sets = [SetData.new(weight: weight, reps: reps, rpe: rpe)]

      confidence = 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def try_keyword_reps_weight(numeric, exercise_raw, rpe, unit, raw)
      match = numeric.match(KEYWORD_REPS_WEIGHT)
      return nil unless match

      reps = match[1].to_i
      weight = match[2].to_f

      sets = [SetData.new(weight: weight, reps: reps, rpe: rpe)]

      confidence = 0.90
      confidence += 0.02 if rpe

      Result.new(
        exercise: exercise_raw,
        sets: sets,
        unit: unit,
        confidence: confidence,
        layer: :regex,
        raw_input: raw
      )
    end

    def validate_result(result)
      suspicious = false

      result.sets.each do |s|
        if s.reps && s.reps > MAX_PLAUSIBLE_REPS
          suspicious = true
        end
        if s.weight && s.weight > MAX_PLAUSIBLE_WEIGHT
          suspicious = true
        end
      end

      if suspicious
        Result.new(
          exercise: result.exercise,
          sets: result.sets,
          unit: result.unit,
          confidence: 0.60,
          layer: result.layer,
          raw_input: result.raw_input
        )
      else
        result
      end
    end
  end
end
