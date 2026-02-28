class FreeFormSessionService
  DEFAULT_STRESS_BUDGET = 5000.0

  def initialize(user)
    @user = user
  end

  def start_workout
    existing = @user.workout_logs.in_progress.where(planned_session_id: nil).first
    if existing
      persist_policy!(existing)
      return existing
    end

    capacity = CapacityCalculator.for_user(@user).capacity_score
    allowed = compute_allowed_stress(capacity)

    workout_log = @user.workout_logs.create!(
      planned_session: nil,
      status: :in_progress,
      started_at: Time.current,
      coaching_mode: "free_form",
      planned_stress: allowed,
      allowed_stress: allowed,
      actual_stress: 0.0,
      capacity_score: capacity
    )

    persist_policy!(workout_log)
    workout_log
  end

  def log_set(workout_log, exercise_name:, set_number:, weight:, reps:, rpe:, confirm_override: false)
    reps = reps.to_i
    rpe = rpe.to_f
    rpe = 7.0 if rpe.zero?
    set_number = set_number.to_i

    # Policy cap enforcement
    violation = PolicyEnforcer.check(
      workout_log: workout_log, exercise_name: exercise_name,
      rpe: rpe, confirm_override: confirm_override
    )

    if violation
      swaps = violation.type == :heavy_neural_block ?
        ExerciseCatalog.compatible_swaps(exercise_name).first(3).map(&:name) : []
      return {
        set_log: nil, violation: violation,
        feedback: { type: :blocked, message: violation.message, suggestions: swaps }
      }
    end

    # Record override
    if confirm_override
      workout_log.increment!(:session_override_count)
      workout_log.update!(override_type: "set_override", override_timestamp: Time.current)
    end

    # Compute stress
    stress = if weight.present? && weight.to_f > 0
      StressCalculator.set_stress(weight: weight, reps: reps, rpe: rpe)
    else
      reps * rpe
    end

    # Lookup catalog entry
    entry = ExerciseCatalog.lookup_for_user(exercise_name, @user)

    # Create set
    set_log = workout_log.exercise_set_logs.create!(
      exercise_name: exercise_name,
      set_number: set_number,
      weight: weight.present? ? weight.to_f : nil,
      reps: reps,
      rpe: rpe,
      stress_units: stress,
      muscle_group: entry&.primary_muscle,
      movement_pattern: entry&.movement_pattern,
      cap_override: confirm_override
    )

    # Update running total
    workout_log.update!(actual_stress: workout_log.cumulative_stress)

    # Fatigue detection + feedback
    workout_log.reload
    fatigue = detect_fatigue(workout_log, exercise_name)
    feedback = fatigue || generate_feedback(workout_log, rpe)

    # Re-evaluate policy if needed
    maybe_reevaluate_policy(workout_log, fatigue_detected: fatigue.present?)

    { set_log: set_log, feedback: feedback }
  end

  def complete_workout(workout_log)
    workout_log.update!(
      actual_stress: workout_log.cumulative_stress,
      completed_at: Time.current,
      status: :completed
    )
  end

  def compute_allowed_stress(capacity)
    recent_logs = @user.workout_logs.completed.where(completed_at: 14.days.ago..)
    base = if recent_logs.any?
      recent_logs.average(:actual_stress).to_f
    else
      DEFAULT_STRESS_BUDGET
    end
    base * capacity
  end

  def generate_feedback(workout_log, rpe)
    ratio = workout_log.stress_ratio
    rpe = rpe.to_f

    if ratio > 1.0
      { type: :warning, message: "You've exceeded the stress limit for this session. Consider reducing remaining sets or weight.", suggestions: ["Reduce weight by 10-15%", "Skip accessory work"] }
    elsif ratio > 0.85
      { type: :caution, message: "Approaching your stress limit (#{(ratio * 100).round}%). Pace your remaining sets.", suggestions: ["Consider lighter final sets"] }
    elsif rpe >= 9.5
      { type: :caution, message: "RPE #{rpe} is very high. Consider lowering weight by 5-10% for remaining sets.", suggestions: ["Lower weight by 5-10%"] }
    elsif rpe <= 5.5 && rpe > 0
      { type: :positive, message: "Feeling strong! You could increase weight slightly if form is solid.", suggestions: ["Increase weight by 5%"] }
    else
      { type: :info, message: "On track — #{(ratio * 100).round}% of session stress used.", suggestions: [] }
    end
  end

  def detect_fatigue(workout_log, exercise_name)
    recent_sets = workout_log.exercise_set_logs
      .where(exercise_name: exercise_name)
      .order(set_number: :desc)
      .limit(2)
      .to_a

    return nil if recent_sets.size < 2

    both_high_rpe = recent_sets.all? { |s| s.rpe >= 9 }
    return nil unless both_high_rpe

    newer, older = recent_sets
    return nil unless newer.reps < older.reps

    { type: :caution, message: "Fatigue detected on #{exercise_name}. Consider reducing weight or moving to the next exercise.", suggestions: ["Reduce weight by 10-15%", "Move to the next exercise"] }
  end

  private

  def persist_policy!(workout_log)
    engine = CoachPolicyEngine.new(@user)
    capacity = workout_log.capacity_score || 1.0

    policy = engine.evaluate(
      intended_muscles: [],
      capacity_score: capacity,
      session_has_heavy_neural: false
    )

    workout_log.update!(
      projected_adaptation_score: policy.projected_adaptation_score,
      risk_band: policy.risk_band.to_s,
      policy_reasons: policy.reasons,
      policy_caps: policy.suggested_caps,
      policy_penalties: policy.penalties.map(&:to_h),
      raw_metrics: policy.raw_metrics,
      override_count_snapshot: @user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count
    )
  end

  def maybe_reevaluate_policy(workout_log, fatigue_detected:)
    return unless fatigue_detected || workout_log.stress_ratio > 0.85

    engine = CoachPolicyEngine.new(@user)
    logged_muscles = workout_log.exercise_set_logs.where.not(muscle_group: nil).distinct.pluck(:muscle_group)

    policy = engine.evaluate(
      intended_muscles: logged_muscles,
      capacity_score: workout_log.capacity_score || 1.0,
      fatigue_state: fatigue_detected
    )

    workout_log.update!(
      projected_adaptation_score: policy.projected_adaptation_score,
      risk_band: policy.risk_band.to_s,
      policy_reasons: policy.reasons,
      policy_caps: policy.suggested_caps,
      policy_penalties: policy.penalties.map(&:to_h),
      raw_metrics: policy.raw_metrics
    )
  end
end
