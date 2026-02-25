class ParserDecisionEngine
  DecisionResult = Data.define(:confidence, :decision, :reasons)

  # Penalties (frozen)
  PENALTY_MISSING_WEIGHT          = 0.15
  PENALTY_MISSING_REPS            = 0.15
  PENALTY_UNKNOWN_EXERCISE        = 0.25
  PENALTY_AMBIGUOUS_TOKEN         = 0.10
  PENALTY_DUPLICATE_SETS_MISMATCH = 0.10
  PENALTY_UNPARSABLE_FRAGMENT     = 0.20
  PENALTY_INVALID_NUMBERS         = 0.20

  MAX_AMBIGUOUS_TOKEN_PENALTIES = 3

  # Routing thresholds
  ACCEPT_THRESHOLD       = 0.85
  RETRY_THRESHOLD        = 0.60
  LLM_FALLBACK_THRESHOLD = 0.40

  # Known-good tokens (not flagged as ambiguous)
  STANDARD_KEYWORDS = %w[x for sets set reps rep did hit got].to_set.freeze
  UNIT_WORDS        = %w[kg kgs kilo kilos lb lbs pound pounds].to_set.freeze
  RPE_WORDS         = %w[rpe].to_set.freeze

  # All individual words from catalog exercise names — used to filter ambiguous tokens
  CATALOG_EXERCISE_WORDS = ExerciseCatalog::EXERCISES
    .flat_map { |e| e.name.scan(/[a-zA-Z]+/).map(&:downcase) }
    .to_set.freeze

  # Detects NxM set notation
  SETS_MULTIPLIER_PATTERN = /\b(\d+)\s*[xX×]\s*(\d+)\b/

  def initialize(raw_text, parsed_output)
    @raw_text = raw_text
    @parsed_output = parsed_output
  end

  def call
    return nil_result unless @parsed_output

    @penalties = []
    @reasons = []

    check_missing_weight
    check_missing_reps
    check_unknown_exercise
    check_ambiguous_tokens
    check_duplicate_sets_mismatch
    check_unparsable_fragment
    check_invalid_numbers

    confidence = (1.0 - @penalties.sum).clamp(0.0, 1.0)
    decision = route(confidence)

    DecisionResult.new(confidence: confidence, decision: decision, reasons: @reasons)
  end

  private

  def nil_result
    DecisionResult.new(confidence: 0.0, decision: :reject, reasons: ["No parsed output"])
  end

  def sets
    @parsed_output.sets
  end

  def exercise
    @parsed_output.exercise
  end

  def exercise_name_words
    @exercise_name_words ||= if exercise.present?
      exercise.scan(/[a-zA-Z]+/).map(&:downcase).to_set
    else
      Set.new
    end
  end

  # --- Penalty checks ---

  def check_missing_weight
    if sets.empty?
      @penalties << PENALTY_MISSING_WEIGHT
      @reasons << "No weight data extracted"
    elsif sets.any? { |s| s.weight.nil? }
      count = sets.count { |s| s.weight.nil? }
      @penalties << PENALTY_MISSING_WEIGHT
      @reasons << "Missing weight on #{count} set(s)"
    end
  end

  def check_missing_reps
    if sets.empty?
      @penalties << PENALTY_MISSING_REPS
      @reasons << "No reps data extracted"
    elsif sets.any? { |s| s.reps.nil? }
      count = sets.count { |s| s.reps.nil? }
      @penalties << PENALTY_MISSING_REPS
      @reasons << "Missing reps on #{count} set(s)"
    end
  end

  def check_unknown_exercise
    return if exercise.blank?

    unless ExerciseCatalog.lookup(exercise)
      @penalties << PENALTY_UNKNOWN_EXERCISE
      @reasons << "Exercise \"#{exercise}\" not found in catalog"
    end
  end

  def check_ambiguous_tokens
    tokens = @raw_text.downcase.scan(/[a-zA-Z]+/)
    known = STANDARD_KEYWORDS | UNIT_WORDS | RPE_WORDS | CATALOG_EXERCISE_WORDS

    ambiguous = tokens.reject { |t| known.include?(t) }
    count = [ambiguous.size, MAX_AMBIGUOUS_TOKEN_PENALTIES].min
    count.times { @penalties << PENALTY_AMBIGUOUS_TOKEN }

    if ambiguous.any?
      @reasons << "Ambiguous token(s): #{ambiguous.first(MAX_AMBIGUOUS_TOKEN_PENALTIES).join(', ')}"
    end
  end

  def check_duplicate_sets_mismatch
    match = @raw_text.match(SETS_MULTIPLIER_PATTERN)
    return unless match

    implied_sets = match[1].to_i
    return unless implied_sets > 1 && implied_sets <= 20
    return unless sets.size == 1
    return if sets.first.weight == implied_sets

    @penalties << PENALTY_DUPLICATE_SETS_MISMATCH
    @reasons << "Raw text implies #{implied_sets} sets but only 1 set was parsed"
  end

  def check_unparsable_fragment
    leftover = @raw_text.downcase.dup

    # Strip exercise name words individually
    exercise_name_words.each do |word|
      leftover.gsub!(/\b#{Regexp.escape(word)}\b/, " ")
    end

    # Strip numbers
    leftover.gsub!(/\d+/, " ")

    # Strip unit words, standard keywords, RPE words
    (UNIT_WORDS | STANDARD_KEYWORDS | RPE_WORDS).each do |word|
      leftover.gsub!(/\b#{Regexp.escape(word)}\b/, " ")
    end

    # Strip separator punctuation
    leftover.gsub!(/[^a-zA-Z\s]/, " ")

    # Check for significant leftover words (2+ chars, not part of exercise name)
    significant = leftover.split.select { |w| w.length >= 2 && !exercise_name_words.include?(w) }

    if significant.any?
      @penalties << PENALTY_UNPARSABLE_FRAGMENT
      @reasons << "Unparsable fragment in input: \"#{significant.join(' ')}\""
    end
  end

  def check_invalid_numbers
    invalid_parts = []

    sets.each_with_index do |s, idx|
      issues = []
      issues << "weight=#{s.weight.to_i}" if s.weight && (s.weight < 0 || s.weight > 1000)
      issues << "reps=#{s.reps}" if s.reps && (s.reps <= 0 || s.reps > 100)
      invalid_parts << "set #{idx + 1} #{issues.join(', ')}" if issues.any?
    end

    if invalid_parts.any?
      @penalties << PENALTY_INVALID_NUMBERS
      @reasons << "Invalid numbers: #{invalid_parts.join('; ')}"
    end
  end

  # --- Routing ---

  def route(confidence)
    if confidence >= ACCEPT_THRESHOLD
      :accept
    elsif confidence >= RETRY_THRESHOLD
      :retry_parse
    elsif confidence >= LLM_FALLBACK_THRESHOLD
      :llm_fallback
    else
      :reject
    end
  end
end
