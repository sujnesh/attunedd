class BiometricAggregator
  DEFAULTS = {
    readiness_score: 2.0 / 3.0,
    recent_load_ratio: 1.0,
    readiness_trend: 1.0
  }.freeze

  def initialize(user)
    @user = user
  end

  def biometrics
    return DEFAULTS.dup unless whoop_data_available?

    {
      readiness_score: compute_readiness_score,
      recent_load_ratio: compute_recent_load_ratio,
      readiness_trend: compute_readiness_trend
    }
  end

  private

  def whoop_data_available?
    @user.whoop_connected? && recent_cycles.any?
  end

  def recent_cycles
    @recent_cycles ||= @user.whoop_cycles.with_recovery.where(start_at: 14.days.ago..).order(start_at: :desc)
  end

  def recent_sleeps
    @recent_sleeps ||= @user.whoop_sleeps.not_naps.where(start_at: 14.days.ago..).order(start_at: :desc)
  end

  # Weighted readiness: recovery(40%) + HRV trend(25%) + RHR deviation(15%) + sleep(20%)
  # Raw range ~0.4-1.2, normalized to 0.0-1.0
  def compute_readiness_score
    raw = recovery_component * 0.4 +
          hrv_trend_component * 0.25 +
          rhr_deviation_component * 0.15 +
          sleep_component * 0.2

    ((raw - 0.4) / 0.8).clamp(0.0, 1.0)
  end

  # Normalize recovery 0-100 → 0.4-1.2
  def recovery_component
    latest = recent_cycles.first
    return 1.0 unless latest&.recovery_score

    score = latest.recovery_score.to_f
    0.4 + (score / 100.0) * 0.8
  end

  # Today's HRV vs 14-day baseline ratio
  def hrv_trend_component
    today_hrv = recent_cycles.first&.hrv_rmssd_ms
    return 1.0 unless today_hrv && today_hrv > 0

    baseline_hrv = recent_cycles.average(:hrv_rmssd_ms)
    return 1.0 unless baseline_hrv && baseline_hrv > 0

    (today_hrv / baseline_hrv).clamp(0.6, 1.3)
  end

  # Higher RHR than baseline = worse recovery
  def rhr_deviation_component
    today_rhr = recent_cycles.first&.resting_hr
    return 1.0 unless today_rhr && today_rhr > 0

    baseline_rhr = recent_cycles.where.not(resting_hr: nil).average(:resting_hr)
    return 1.0 unless baseline_rhr && baseline_rhr > 0

    ratio = baseline_rhr / today_rhr.to_f
    ratio.clamp(0.7, 1.2)
  end

  # Normalize sleep performance 0-100 → 0.5-1.2
  def sleep_component
    latest_sleep = recent_sleeps.first
    return 1.0 unless latest_sleep&.sleep_performance_pct

    score = latest_sleep.sleep_performance_pct.to_f
    0.5 + (score / 100.0) * 0.7
  end

  # 7-day avg strain vs 14-day avg strain
  def compute_recent_load_ratio
    seven_day = @user.whoop_cycles.where(start_at: 7.days.ago..).where.not(strain: nil)
    fourteen_day = @user.whoop_cycles.where(start_at: 14.days.ago..).where.not(strain: nil)

    avg_7 = seven_day.average(:strain)
    avg_14 = fourteen_day.average(:strain)

    return 1.0 unless avg_7 && avg_14 && avg_14 > 0

    (avg_7 / avg_14).to_f
  end

  # Compare last 3 days recovery vs days 4-6 recovery
  def compute_readiness_trend
    recent_3 = recent_cycles.select { |c| c.start_at >= 3.days.ago }
    previous_3 = recent_cycles.select { |c| c.start_at < 3.days.ago && c.start_at >= 6.days.ago }

    return 1.0 if recent_3.empty? || previous_3.empty?

    recent_avg = recent_3.filter_map(&:recovery_score).then { |scores| scores.any? ? scores.sum.to_f / scores.size : nil }
    previous_avg = previous_3.filter_map(&:recovery_score).then { |scores| scores.any? ? scores.sum.to_f / scores.size : nil }

    return 1.0 unless recent_avg && previous_avg && previous_avg > 0

    change = (recent_avg - previous_avg) / previous_avg

    if change >= 0.10
      1.05
    elsif change <= -0.10
      0.95
    else
      1.0
    end
  end
end
