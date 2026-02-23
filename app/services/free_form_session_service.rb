class FreeFormSessionService
  DEFAULT_STRESS_BUDGET = 5000.0

  def initialize(user)
    @user = user
  end

  # Returns a stress budget scaled by current capacity.
  # Uses the average actual_stress from completed sessions in the last 14 days,
  # or DEFAULT_STRESS_BUDGET if no history exists.
  def compute_allowed_stress(capacity)
    recent_logs = @user.workout_logs.completed.where(completed_at: 14.days.ago..)
    base = if recent_logs.any?
      recent_logs.average(:actual_stress).to_f
    else
      DEFAULT_STRESS_BUDGET
    end
    base * capacity
  end

  # Same ratio-based + RPE-based feedback thresholds as SessionControllerService#generate_feedback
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

  # Detects fatigue: 2 consecutive sets of the same exercise with RPE >= 9 AND reps decreasing
  def detect_fatigue(workout_log, exercise_name)
    recent_sets = workout_log.exercise_set_logs
      .where(exercise_name: exercise_name)
      .order(set_number: :desc)
      .limit(2)
      .to_a

    return nil if recent_sets.size < 2

    # Both sets must have RPE >= 9
    both_high_rpe = recent_sets.all? { |s| s.rpe >= 9 }
    return nil unless both_high_rpe

    # Reps must be decreasing (more recent set has fewer reps)
    newer, older = recent_sets # desc order: newer first
    return nil unless newer.reps < older.reps

    { type: :caution, message: "Fatigue detected on #{exercise_name}. Consider reducing weight or moving to the next exercise.", suggestions: ["Reduce weight by 10-15%", "Move to the next exercise"] }
  end
end
