class PolicyEnforcer
  Violation = Data.define(:type, :message, :details)

  def self.check(workout_log:, exercise_name:, rpe:, confirm_override: false)
    caps = (workout_log.policy_caps || {}).symbolize_keys
    return nil if caps.blank?

    # 1. Heavy Neural Block
    if caps[:block_heavy_neural] && ExerciseCatalog.heavy_neural?(exercise_name)
      unless confirm_override
        return Violation.new(type: :heavy_neural_block,
          message: "#{exercise_name} is blocked — recovery state restricts heavy compound lifts.",
          details: { exercise_name: exercise_name, cap: "block_heavy_neural" })
      end
    end

    # 2. RPE Cap
    max_rpe = caps[:max_rpe]
    if max_rpe && rpe.to_f > max_rpe.to_f
      unless confirm_override
        return Violation.new(type: :rpe_cap,
          message: "RPE #{rpe} exceeds coach limit of #{max_rpe}.",
          details: { rpe: rpe.to_f, max_rpe: max_rpe.to_f })
      end
    end

    # 3. Stress Cap
    max_stress_pct = caps[:max_allowed_stress_pct]
    if max_stress_pct && workout_log.allowed_stress&.positive?
      current_pct = (workout_log.actual_stress / workout_log.allowed_stress) * 100.0
      if current_pct >= max_stress_pct.to_f
        unless confirm_override
          return Violation.new(type: :stress_cap,
            message: "Session stress at #{current_pct.round}% — cap is #{max_stress_pct}%.",
            details: { current_pct: current_pct.round, max_pct: max_stress_pct.to_f })
        end
      end
    end

    nil
  end
end
