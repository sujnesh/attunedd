class CapacityCalculator
  def self.for_user(user)
    biometrics = BiometricAggregator.new(user).biometrics
    new(**biometrics)
  end

  def initialize(readiness_score: 2.0 / 3.0, recent_load_ratio: 1.0, readiness_trend: 1.0)
    @readiness_score = readiness_score
    @recent_load_ratio = recent_load_ratio
    @readiness_trend = readiness_trend
  end

  def capacity_score
    factor = readiness_factor * @readiness_trend * load_modifier
    factor.clamp(0.6, 1.2)
  end

  private

  # Maps readiness_score 0.0-1.0 → 0.6-1.2
  def readiness_factor
    0.6 + @readiness_score * 0.6
  end

  def load_modifier
    ratio = @recent_load_ratio

    if ratio > 1.3
      0.8
    elsif ratio > 1.15
      0.9
    elsif ratio < 0.7
      1.1
    else
      1.0
    end
  end
end
