class CoachingLineEngine
  # Fixed priority order for tie-breaking dominant penalty resolution.
  CATEGORY_PRIORITY = %w[
    recovery_window
    systemic_fatigue
    load_management
    stimulus_balance
    override_behavior
  ].freeze

  MINOR_FLAG_THRESHOLD = 10

  # Tone mapping: risk_band → tone
  TONE_MAP = {
    optimal: :encouraging,
    suboptimal: :cautionary,
    high_risk: :protective
  }.freeze

  Result = Data.define(:headline, :tone, :primary_factor, :nudges, :positive_notes)

  # Main entry point. Accepts raw data, not ActiveRecord objects.
  #
  # @param penalties [Array<Hash>] Each with :category, :points, :reason, :metric_key
  # @param raw_metrics [Hash] With :capacity_score, :rolling_strain_ratio, :recently_trained_muscles, etc.
  # @param capacity_score [Float] 0.6-1.2
  # @param risk_band [Symbol] :optimal, :suboptimal, :high_risk
  # @param coaching_mode [String] "push", "maintain", "fatigue_management", "free_form"
  # @param compliance_breakdown [Array<Hash>] Optional, each with :muscle, :target, :actual, :ratio
  def self.call(penalties:, raw_metrics:, capacity_score:, risk_band:, coaching_mode: "maintain", compliance_breakdown: [])
    new(penalties, raw_metrics, capacity_score, risk_band, coaching_mode, compliance_breakdown).build
  end

  def initialize(penalties, raw_metrics, capacity_score, risk_band, coaching_mode, compliance_breakdown)
    @penalties = penalties.map { |p| p.is_a?(Hash) ? p.symbolize_keys : p.to_h }
    @raw_metrics = raw_metrics.symbolize_keys
    @capacity_score = capacity_score.to_f
    @risk_band = risk_band.to_sym
    @coaching_mode = coaching_mode.to_s
    @compliance_breakdown = compliance_breakdown
  end

  def build
    dominant = resolve_dominant_category
    total_points = @penalties.sum { |p| p[:points].to_i }
    tone = TONE_MAP.fetch(@risk_band, :neutral)

    headline = build_headline(dominant, total_points)
    nudges = build_nudges
    positive_notes = build_positive_notes

    Result.new(
      headline: headline,
      tone: tone,
      primary_factor: dominant,
      nudges: nudges,
      positive_notes: positive_notes
    )
  end

  private

  # --- Dominant Penalty Resolution (Deterministic) ---
  #
  # 1. Group penalties by category
  # 2. Sum points per category
  # 3. Highest sum wins
  # 4. Ties broken by CATEGORY_PRIORITY order
  # 5. Total < MINOR_FLAG_THRESHOLD → "minor_flags"
  # 6. Empty penalties → nil (optimal branch)
  def resolve_dominant_category
    return nil if @penalties.empty?

    total = @penalties.sum { |p| p[:points].to_i }
    return "minor_flags" if total < MINOR_FLAG_THRESHOLD

    grouped = @penalties.group_by { |p| p[:category].to_s }
    sums = grouped.transform_values { |ps| ps.sum { |p| p[:points].to_i } }

    max_points = sums.values.max
    tied = sums.select { |_, v| v == max_points }.keys

    if tied.size == 1
      tied.first
    else
      # Resolve tie by fixed priority order
      CATEGORY_PRIORITY.find { |cat| tied.include?(cat) } || tied.first
    end
  end

  # --- Headline Templates ---

  def build_headline(dominant, total_points)
    case dominant
    when nil
      "You're fully recovered and cleared. Push hard today."
    when "minor_flags"
      "Minor flags, but you're in a good spot. Train smart."
    when "recovery_window"
      recovery_headline
    when "systemic_fatigue"
      fatigue_headline
    when "load_management"
      load_headline
    when "stimulus_balance"
      "Some muscle groups are overworked while others are undertrained. Rebalance."
    when "override_behavior"
      override_headline
    else
      "Minor flags, but you're in a good spot. Train smart."
    end
  end

  def recovery_headline
    muscles = @raw_metrics[:recently_trained_muscles]
    heavy = @raw_metrics[:heavy_neural_48h]

    subject = if heavy
      "yesterday's heavy session"
    elsif muscles.is_a?(Array) && muscles.any?
      muscles.first.to_s.gsub("_", " ")
    else
      "a recent session"
    end

    mode_instruction = case @coaching_mode
    when "fatigue_management" then "Keep it light and focus on recovery"
    when "push" then "You can still push, but be mindful of overlap"
    else "Train lighter today"
    end

    "Your body is still processing #{subject}. #{mode_instruction}."
  end

  def fatigue_headline
    capacity_pct = (@capacity_score * 100).round

    if @risk_band == :high_risk
      "Recovery is the priority today. Your capacity is at #{capacity_pct}%."
    else
      "Fatigue is elevated. Dial back intensity and protect your recovery."
    end
  end

  def load_headline
    ratio = @raw_metrics[:rolling_strain_ratio]
    ratio_str = ratio.is_a?(Numeric) ? "#{ratio.round(2)}x" : "above"

    "Your training load is running hot — #{ratio_str} your baseline. Ease off."
  end

  def override_headline
    overrides_14d = @raw_metrics[:overrides_14d].to_i
    overrides_7d = @raw_metrics[:overrides_7d].to_i
    n = [overrides_14d, overrides_7d].max

    "You've overridden rest #{n} times recently. The system is tracking this."
  end

  # --- Nudges ---
  # One nudge per active penalty, using raw_metrics for specificity.

  def build_nudges
    @penalties.map { |p| nudge_for(p) }.compact.uniq
  end

  def nudge_for(penalty)
    key = penalty[:metric_key].to_s
    case key
    when "recently_trained_muscle"
      muscles = @raw_metrics[:recently_trained_muscles]
      muscle_name = muscles.is_a?(Array) && muscles.any? ? muscles.first.to_s.gsub("_", " ") : "a muscle group"
      "#{muscle_name.capitalize} was trained within 48 hours — recovery window active."
    when "heavy_neural_48h"
      "Heavy compound lift done within 48 hours — neural recovery still in progress."
    when "low_capacity"
      "Recovery capacity is very low (#{(@capacity_score * 100).round}%). Rest is the best investment right now."
    when "reduced_capacity"
      "Recovery capacity is reduced (#{(@capacity_score * 100).round}%). Moderate your effort."
    when "session_fatigue"
      "Fatigue was detected during your session. Listen to your body."
    when "stress_ratio_high"
      ratio = @raw_metrics[:rolling_strain_ratio]
      "Your 7-day load is #{ratio.is_a?(Numeric) ? "#{((ratio - 1) * 100).round}%" : "significantly"} above your 14-day baseline."
    when "stress_ratio_elevated"
      ratio = @raw_metrics[:rolling_strain_ratio]
      "Your 7-day load is #{ratio.is_a?(Numeric) ? "#{((ratio - 1) * 100).round}%" : "moderately"} above your 14-day baseline."
    when "overtrained_muscle"
      muscles = @raw_metrics[:overtrained_muscles]
      muscle_name = muscles.is_a?(Array) && muscles.any? ? muscles.first.to_s.gsub("_", " ") : "a muscle group"
      "#{muscle_name.capitalize} already exceeds its weekly target. Back off that group."
    when "deficit_avoidance"
      muscles = @raw_metrics[:deficit_muscles]
      muscle_name = muscles.is_a?(Array) && muscles.any? ? muscles.first.to_s.gsub("_", " ") : "undertrained groups"
      "#{muscle_name.capitalize} is significantly undertrained this week. Consider including it."
    when "overrides_14d"
      "#{@raw_metrics[:overrides_14d].to_i} rest overrides in the past 14 days. The pattern is being tracked."
    when "overrides_7d"
      "#{@raw_metrics[:overrides_7d].to_i} rest overrides in the past 7 days."
    else
      penalty[:reason]
    end
  end

  # --- Positive Notes ---
  # Drawn from compliance data and coaching mode.

  def build_positive_notes
    notes = []

    # Compliance-based positive notes
    if @compliance_breakdown.is_a?(Array)
      on_track = @compliance_breakdown.select { |b| b[:ratio].to_f >= 0.80 && b[:ratio].to_f <= 1.2 && b[:target].to_i > 0 }
      if on_track.any?
        muscle = on_track.first[:muscle].to_s.gsub("_", " ").capitalize
        notes << "#{muscle} volume is on track this week."
      end
    end

    # Mode-based positive notes
    if @penalties.empty? && @coaching_mode == "push"
      notes << "High recovery — you can afford to push today."
    end

    if @capacity_score >= 1.05 && @penalties.any?
      notes << "Your recovery is strong despite the flags."
    end

    notes
  end
end
