class CoachPolicyEngine
  Penalty = Data.define(:category, :points, :reason, :metric_key)

  PolicyResult = Data.define(
    :projected_adaptation_score, # integer 0..100
    :risk_band,                  # :optimal / :suboptimal / :high_risk
    :reasons,                    # array of short factual strings (derived from penalties)
    :suggested_caps,             # {max_rpe:, max_allowed_stress_pct:, block_heavy_neural:, max_cardio_zone:}
    :override_required,          # boolean (true when risk_band != :optimal)
    :penalties,                  # array of Penalty structs
    :raw_metrics                 # hash of contextual metrics
  )

  VALID_CATEGORIES = %w[recovery_window systemic_fatigue load_management stimulus_balance override_behavior].freeze
  VALID_METRIC_KEYS = %w[
    recently_trained_muscle heavy_neural_48h low_capacity reduced_capacity session_fatigue
    stress_ratio_high stress_ratio_elevated overtrained_muscle deficit_avoidance
    overrides_14d overrides_7d
  ].freeze

  def initialize(user)
    @user = user
  end

  def evaluate(intended_muscles: [], capacity_score: 1.0, fatigue_state: false, session_has_heavy_neural: false)
    penalties = []

    # --- Recovery Window ---
    recently_trained = recently_trained_muscles_48h
    heavy_neural_recent = recent_heavy_neural_48h?

    overlapping = intended_muscles.select { |m| recently_trained.include?(m) }
    if overlapping.any?
      penalties << Penalty.new(
        category: "recovery_window", points: 10,
        reason: "#{overlapping.first.titleize.gsub('_', ' ')} trained within 48h",
        metric_key: "recently_trained_muscle"
      )
    end

    if heavy_neural_recent && session_has_heavy_neural
      penalties << Penalty.new(
        category: "recovery_window", points: 12,
        reason: "Heavy compound lift within 48h",
        metric_key: "heavy_neural_48h"
      )
    end

    # --- Systemic Fatigue ---
    if capacity_score < 0.75
      penalties << Penalty.new(
        category: "systemic_fatigue", points: 15,
        reason: "Capacity at #{(capacity_score * 100).round}% (very low)",
        metric_key: "low_capacity"
      )
    elsif capacity_score < 0.85
      penalties << Penalty.new(
        category: "systemic_fatigue", points: 8,
        reason: "Capacity at #{(capacity_score * 100).round}% (reduced)",
        metric_key: "reduced_capacity"
      )
    end

    if fatigue_state
      penalties << Penalty.new(
        category: "systemic_fatigue", points: 8,
        reason: "Fatigue detected during session",
        metric_key: "session_fatigue"
      )
    end

    # --- Load Management ---
    stress_ratio = rolling_stress_ratio
    if stress_ratio > 1.25
      penalties << Penalty.new(
        category: "load_management", points: 15,
        reason: "Weekly stress #{(stress_ratio * 100).round}% of baseline (high)",
        metric_key: "stress_ratio_high"
      )
    elsif stress_ratio > 1.15
      penalties << Penalty.new(
        category: "load_management", points: 8,
        reason: "Weekly stress #{(stress_ratio * 100).round}% of baseline (elevated)",
        metric_key: "stress_ratio_elevated"
      )
    end

    # --- Stimulus Balance ---
    overtrained_list = []
    deficit_list = []
    if intended_muscles.any?
      overtrained_list = overtrained_muscles(intended_muscles)
      if overtrained_list.any?
        penalties << Penalty.new(
          category: "stimulus_balance", points: 8,
          reason: "#{overtrained_list.first.titleize.gsub('_', ' ')} already at 120%+ weekly target",
          metric_key: "overtrained_muscle"
        )
      end

      deficit_list = muscles_with_major_deficit
      if deficit_list.any? && (intended_muscles & deficit_list).empty?
        penalties << Penalty.new(
          category: "stimulus_balance", points: 6,
          reason: "Session skips #{deficit_list.first.titleize.gsub('_', ' ')} (>50% deficit)",
          metric_key: "deficit_avoidance"
        )
      end
    end

    # --- Override Behavior ---
    overrides_7d = override_count(7)
    overrides_14d = override_count(14)

    if overrides_14d >= 3
      penalties << Penalty.new(
        category: "override_behavior", points: 10,
        reason: "#{overrides_14d} rest overrides in 14 days",
        metric_key: "overrides_14d"
      )
    elsif overrides_7d >= 2
      penalties << Penalty.new(
        category: "override_behavior", points: 6,
        reason: "#{overrides_7d} rest overrides in 7 days",
        metric_key: "overrides_7d"
      )
    end

    # --- Compute Result ---
    total_deducted = penalties.sum(&:points)
    score = [100 - total_deducted, 0].max
    reasons = penalties.map(&:reason)
    band = score_to_band(score)
    caps = compute_caps(band, capacity_score)
    override_required = band != :optimal

    raw_metrics = {
      capacity_score: capacity_score.to_f,
      rolling_strain_ratio: stress_ratio.to_f,
      recently_trained_muscles: recently_trained.to_a,
      heavy_neural_48h: heavy_neural_recent,
      overrides_7d: overrides_7d,
      overrides_14d: overrides_14d,
      overtrained_muscles: overtrained_list,
      deficit_muscles: deficit_list
    }

    # Invariant assertion (dev/test only)
    if Rails.env.development? || Rails.env.test?
      expected = [100 - total_deducted, 0].max
      unless score == expected
        raise "CoachPolicyEngine invariant violated: score=#{score}, expected=#{expected}, penalties=#{penalties.map(&:to_h)}"
      end
    end

    PolicyResult.new(
      projected_adaptation_score: score,
      risk_band: band,
      reasons: reasons,
      suggested_caps: caps,
      override_required: override_required,
      penalties: penalties,
      raw_metrics: raw_metrics
    )
  end

  # --- Class helpers to extract session context ---

  def self.intended_muscles_from_session(session_json)
    return [] unless session_json&.dig("blocks")

    session_json["blocks"].flat_map { |b| b["exercises"] || [] }
      .filter_map { |ex| ExerciseCatalog.lookup(ex["name"])&.primary_muscle }
      .uniq
  end

  def self.session_has_heavy_neural?(session_json)
    return false unless session_json&.dig("blocks")

    session_json["blocks"].flat_map { |b| b["exercises"] || [] }
      .any? { |ex| ExerciseCatalog.heavy_neural?(ex["name"]) }
  end

  private

  def recently_trained_muscles_48h
    ExerciseSetLog.joins(:workout_log)
      .where(workout_logs: { user_id: @user.id })
      .where(workout_logs: { completed_at: 48.hours.ago.. })
      .where.not(muscle_group: nil)
      .distinct.pluck(:muscle_group).to_set
  end

  def recent_heavy_neural_48h?
    ExerciseSetLog.joins(:workout_log)
      .where(workout_logs: { user_id: @user.id })
      .where(workout_logs: { completed_at: 48.hours.ago.. })
      .where(exercise_name: ExerciseCatalog::HEAVY_NEURAL_NAMES.to_a)
      .exists?
  end

  def rolling_stress_ratio
    AttuneddStrainCalculator.rolling_strain_ratio(user: @user)
  end

  def compliance_breakdown
    @compliance_breakdown ||= ComplianceTracker.new(@user).breakdown
  end

  def overtrained_muscles(intended_muscles)
    compliance_breakdown
      .select { |b| intended_muscles.include?(b[:muscle]) && b[:ratio] >= 1.2 }
      .map { |b| b[:muscle] }
  end

  def muscles_with_major_deficit
    compliance_breakdown
      .select { |b| b[:target] > 0 && b[:ratio] < 0.5 }
      .map { |b| b[:muscle] }
  end

  def override_count(days)
    @user.workout_logs.where(override_flag: true, started_at: days.days.ago..).count
  end

  def score_to_band(score)
    if score >= 85 then :optimal
    elsif score >= 70 then :suboptimal
    else :high_risk
    end
  end

  def compute_caps(band, capacity_score)
    effective_band = capacity_score < 0.75 ? :high_risk : band

    case effective_band
    when :optimal
      { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false, max_cardio_zone: 5 }
    when :suboptimal
      { max_rpe: 8, max_allowed_stress_pct: 85, block_heavy_neural: false, max_cardio_zone: 5 }
    when :high_risk
      { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true, max_cardio_zone: 3 }
    end
  end
end
