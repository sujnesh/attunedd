class AttuneddStrainCalculator
  ZONE_INTENSITY = {
    2 => 1.0,
    3 => 1.4,
    4 => 1.8,
    5 => 1.8
  }.freeze

  CARDIO_MULTIPLIER = 1.1
  STRENGTH_SCALE = 75.0
  MAX_COMPONENT_ASU = 120.0
  MAX_DAILY_ASU = 150.0
  BASELINE_WEEKS = 4

  def self.strength_asu(user:, raw_strength_stress:)
    baseline = strength_baseline(user)
    return 0.0 if baseline.zero?

    asu = (raw_strength_stress.to_f / baseline) * STRENGTH_SCALE
    asu.clamp(0.0, MAX_COMPONENT_ASU)
  end

  def self.cardio_asu(duration_minutes:, zone:)
    intensity = ZONE_INTENSITY.fetch(normalize_zone(zone), 1.0)
    asu = duration_minutes.to_f * intensity * CARDIO_MULTIPLIER
    asu.clamp(0.0, MAX_COMPONENT_ASU)
  end

  def self.daily_asu(user:, workout_log:)
    strength_stress = 0.0
    cardio_stress = 0.0

    if workout_log.strength_session?
      strength_stress = workout_log.actual_stress.to_f
    else
      cardio_stress = workout_log.actual_stress.to_f
    end

    s_asu = strength_stress.positive? ? strength_asu(user: user, raw_strength_stress: strength_stress) : 0.0
    c_asu = cardio_stress.positive? ? cardio_asu(duration_minutes: cardio_duration(workout_log), zone: cardio_zone(workout_log)) : 0.0

    (s_asu + c_asu).clamp(0.0, MAX_DAILY_ASU)
  end

  def self.rolling_strain_ratio(user:)
    baseline = strength_baseline(user)
    total_7 = compute_total_asu(user, 7, baseline)
    total_14 = compute_total_asu(user, 14, baseline)
    avg_7 = total_7 / 7.0
    avg_14 = total_14 / 14.0
    return 1.0 if avg_14.zero?

    avg_7 / avg_14
  end

  def self.total_asu(user:, days:)
    compute_total_asu(user, days, strength_baseline(user))
  end

  private_class_method def self.compute_total_asu(user, days, baseline)
    logs = user.workout_logs.completed.where(completed_at: days.days.ago..)
    return 0.0 unless logs.exists?

    logs.sum do |log|
      compute_daily_asu(log, baseline)
    end
  end

  private_class_method def self.compute_daily_asu(workout_log, baseline)
    if workout_log.strength_session?
      raw = workout_log.actual_stress.to_f
      if raw.positive? && baseline.positive?
        ((raw / baseline) * STRENGTH_SCALE).clamp(0.0, MAX_COMPONENT_ASU)
      else
        0.0
      end
    else
      cardio_asu(duration_minutes: cardio_duration(workout_log), zone: cardio_zone(workout_log))
    end
  end

  private_class_method def self.strength_baseline(user)
    cutoff = BASELINE_WEEKS.weeks.ago
    recent = user.workout_logs.completed
      .where(completed_at: cutoff..)
      .where.not(actual_stress: nil)

    strength_logs = recent.select(&:strength_session?)
    avg = if strength_logs.any?
      strength_logs.sum { |l| l.actual_stress.to_f } / strength_logs.size
    else
      0.0
    end

    return avg if avg.positive?

    plan = user.active_plan
    return 0.0 unless plan

    plan.planned_sessions.sum { |s| s.session_json ? StressCalculator.planned_stress(s.session_json) : 0.0 }
  end

  private_class_method def self.cardio_duration(workout_log)
    return 0.0 unless workout_log.planned_session&.session_json

    total = 0.0
    workout_log.planned_session.session_json["blocks"]&.each do |block|
      block["exercises"]&.each do |ex|
        total += ex["duration_minutes"].to_f
      end
    end
    total
  end

  private_class_method def self.cardio_zone(workout_log)
    return 2 unless workout_log.planned_session&.session_json

    zones = []
    workout_log.planned_session.session_json["blocks"]&.each do |block|
      block["exercises"]&.each do |ex|
        zone_num = normalize_zone(ex["zone"])
        zones << zone_num if zone_num.positive?
      end
    end

    zones.any? ? zones.max : 2
  end

  private_class_method def self.normalize_zone(zone)
    case zone
    when Integer
      zone
    when String
      zone.scan(/\d+/).first.to_i
    else
      0
    end
  end
end
