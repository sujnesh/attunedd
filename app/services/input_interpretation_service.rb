class InputInterpretationService
  def initialize(raw_text)
    @raw_text = raw_text.to_s.strip
  end

  def call
    return empty_result if @raw_text.blank?

    parser = WorkoutParser::Parser.new(user: nil, llm_client: nil)
    parse_result = parser.call(@raw_text)
    decision = ParserDecisionEngine.new(@raw_text, parse_result).call

    {
      status: map_status(decision.decision),
      confidence: decision.confidence.round(2),
      preview: build_preview(parse_result),
      exercise: parse_result.exercise,
      sets: format_sets(parse_result.sets),
      unit: parse_result.unit,
      reasons: decision.reasons
    }
  end

  private

  def map_status(decision)
    case decision
    when :accept          then "high_confidence"
    when :retry_parse     then "medium_confidence"
    when :llm_fallback    then "low_confidence"
    when :reject          then "unrecognized"
    else "unrecognized"
    end
  end

  def build_preview(result)
    return nil if result.exercise.blank? && result.sets.empty?

    parts = []
    parts << result.exercise if result.exercise.present?
    summary = format_sets_summary(result.sets, result.unit)
    parts << summary if summary.present?

    parts.join(" \u2014 ")
  end

  def format_sets_summary(sets, unit)
    return nil if sets.empty?

    unit_suffix = unit ? " #{unit}" : ""
    first = sets.first
    parts = ["#{format_number(first.weight)}#{unit_suffix}\u00d7#{first.reps}"]

    sets.drop(1).each do |s|
      if s.weight == first.weight
        parts << s.reps.to_s
      else
        parts << "#{format_number(s.weight)}#{unit_suffix}\u00d7#{s.reps}"
      end
    end

    parts.join(", ")
  end

  def format_number(n)
    return n.to_s if n.nil?

    n == n.to_i ? n.to_i.to_s : n.to_s
  end

  def format_sets(sets)
    sets.map do |s|
      { weight: s.weight, reps: s.reps, rpe: s.rpe }
    end
  end

  def empty_result
    {
      status: "empty",
      confidence: 0.0,
      preview: nil,
      exercise: nil,
      sets: [],
      unit: nil,
      reasons: []
    }
  end
end
