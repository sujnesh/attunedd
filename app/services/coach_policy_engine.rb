class CoachPolicyEngine
  PolicyResult = Data.define(
    :projected_adaptation_score, # integer 0..100
    :risk_band,                  # :optimal / :suboptimal / :high_risk
    :reasons,                    # array of short factual strings
    :suggested_caps,             # {max_rpe:, max_allowed_stress_pct:, block_heavy_neural:, max_cardio_zone:}
    :override_required           # boolean (true when risk_band != :optimal)
  )

  def initialize(user)
    @user = user
  end

  def evaluate(intended_muscles: [], capacity_score: 1.0, fatigue_state: false, session_has_heavy_neural: false)
    score = 100
    reasons = []

    # --- Recovery Window ---
    recently_trained = recently_trained_muscles_48h
    heavy_neural_recent = recent_heavy_neural_48h?

    overlapping = intended_muscles.select { |m| recently_trained.include?(m) }
    if overlapping.any?
      score -= 10
      reasons << "#{overlapping.first.titleize.gsub('_', ' ')} trained within 48h"
    end

    if heavy_neural_recent && session_has_heavy_neural
      score -= 12
      reasons << "Heavy compound lift within 48h"
    end

    # --- Systemic Fatigue ---
    if capacity_score < 0.75
      score -= 15
      reasons << "Capacity at #{(capacity_score * 100).round}% (very low)"
    elsif capacity_score < 0.85
      score -= 8
      reasons << "Capacity at #{(capacity_score * 100).round}% (reduced)"
    end

    if fatigue_state
      score -= 8
      reasons << "Fatigue detected during session"
    end

    # --- Load Management ---
    stress_ratio = rolling_stress_ratio
    if stress_ratio > 1.25
      score -= 15
      reasons << "Weekly stress #{(stress_ratio * 100).round}% of baseline (high)"
    elsif stress_ratio > 1.15
      score -= 8
      reasons << "Weekly stress #{(stress_ratio * 100).round}% of baseline (elevated)"
    end

    # --- Stimulus Balance ---
    if intended_muscles.any?
      overtrained = overtrained_muscles(intended_muscles)
      if overtrained.any?
        score -= 8
        reasons << "#{overtrained.first.titleize.gsub('_', ' ')} already at 120%+ weekly target"
      end

      major_deficit_muscles = muscles_with_major_deficit
      if major_deficit_muscles.any? && (intended_muscles & major_deficit_muscles).empty?
        score -= 6
        reasons << "Session skips #{major_deficit_muscles.first.titleize.gsub('_', ' ')} (>50% deficit)"
      end
    end

    # --- Override Behavior ---
    overrides_7d = override_count(7)
    overrides_14d = override_count(14)

    if overrides_14d >= 3
      score -= 10
      reasons << "#{overrides_14d} rest overrides in 14 days"
    elsif overrides_7d >= 2
      score -= 6
      reasons << "#{overrides_7d} rest overrides in 7 days"
    end

    # --- Compute Result ---
    score = score.clamp(0, 100)
    band = score_to_band(score)
    caps = compute_caps(band, capacity_score)
    override_required = band != :optimal

    PolicyResult.new(
      projected_adaptation_score: score,
      risk_band: band,
      reasons: reasons,
      suggested_caps: caps,
      override_required: override_required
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
    baseline = stress_baseline
    return 1.0 if baseline.zero?

    current = @user.workout_logs.completed
      .where(completed_at: 7.days.ago..).sum(:actual_stress)
    current / baseline
  end

  def stress_baseline
    past = @user.workout_logs.completed
      .where(completed_at: 5.weeks.ago..1.week.ago).sum(:actual_stress)
    avg = past / 4.0
    return avg if avg > 0

    plan = @user.active_plan
    return 5000.0 unless plan&.plan_json

    plan.plan_json.sum { |t| StressCalculator.planned_stress(t) }
  end

  def overtrained_muscles(intended_muscles)
    tracker = ComplianceTracker.new(@user)
    breakdown = tracker.breakdown
    breakdown.select { |b| intended_muscles.include?(b[:muscle]) && b[:ratio] >= 1.2 }
             .map { |b| b[:muscle] }
  end

  def muscles_with_major_deficit
    tracker = ComplianceTracker.new(@user)
    tracker.breakdown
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
