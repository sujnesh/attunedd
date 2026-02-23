class SessionControllerService
  def initialize(user, planned_session)
    @user = user
    @planned_session = planned_session
  end

  def start_workout
    # Return existing in-progress log if one exists
    existing = @planned_session.active_workout_log
    return existing if existing

    capacity = CapacityCalculator.for_user(@user).capacity_score
    planned = StressCalculator.planned_stress(@planned_session.session_json)
    allowed = planned * capacity

    @planned_session.workout_logs.create!(
      user: @user,
      started_at: Time.current,
      planned_stress: planned,
      allowed_stress: allowed,
      capacity_score: capacity,
      status: :in_progress
    )
  end

  def start_workout_with_override
    existing = @planned_session.active_workout_log
    return existing if existing

    capacity = CapacityCalculator.for_user(@user).capacity_score * 0.75
    planned = StressCalculator.planned_stress(@planned_session.session_json)
    allowed = planned * capacity * 0.60

    @planned_session.workout_logs.create!(
      user: @user,
      started_at: Time.current,
      planned_stress: planned,
      allowed_stress: allowed,
      capacity_score: capacity,
      coaching_mode: "fatigue_management",
      override_flag: true,
      status: :in_progress
    )
  end

  def log_set(workout_log, exercise_name:, set_number:, weight:, reps:, rpe:, block_name: nil, exercise_index: nil)
    # Override constraints: block heavy neural lifts
    if workout_log.override_flag? && ExerciseCatalog.heavy_neural?(exercise_name)
      swaps = ExerciseCatalog.compatible_swaps(exercise_name)
      swap_names = swaps.first(3).map(&:name)
      return {
        set_log: nil,
        feedback: { type: :warning, message: "Heavy lifts are not allowed during override sessions. Try a lighter alternative.", suggestions: swap_names }
      }
    end

    # Override constraints: cap RPE at 7
    rpe = [rpe.to_f, 7.0].min if workout_log.override_flag?

    stress = if weight.present? && weight.to_f > 0
      StressCalculator.set_stress(weight: weight, reps: reps, rpe: rpe)
    else
      # Bodyweight: use reps × RPE as rough stress
      reps.to_i * rpe.to_f
    end

    set_log = workout_log.exercise_set_logs.create!(
      exercise_name: exercise_name,
      set_number: set_number.to_i,
      weight: weight.present? ? weight.to_f : nil,
      reps: reps.to_i,
      rpe: rpe.to_f,
      stress_units: stress,
      block_name: block_name,
      exercise_index: exercise_index
    )

    # Recalibrate allowed_stress on first set of each exercise (now we have real weights)
    recalibrate_if_needed(workout_log, exercise_name, set_log)

    # Update running total
    workout_log.update!(actual_stress: workout_log.cumulative_stress)

    feedback = generate_feedback(workout_log, rpe)

    { set_log: set_log, feedback: feedback }
  end

  def complete_workout(workout_log)
    workout_log.update!(
      actual_stress: workout_log.cumulative_stress,
      completed_at: Time.current,
      status: :completed
    )
  end

  def abandon_workout(workout_log)
    workout_log.update!(
      actual_stress: workout_log.cumulative_stress,
      completed_at: Time.current,
      status: :abandoned
    )
  end

  private

  def recalibrate_if_needed(workout_log, exercise_name, set_log)
    # Only recalibrate on first set per exercise
    return unless set_log.set_number == 1
    return unless set_log.weight && set_log.weight > 0

    # Find the exercise in the session template
    session_json = @planned_session.session_json
    return unless session_json["blocks"]

    session_json["blocks"].each do |block|
      block["exercises"]&.each do |ex|
        next unless ex["name"] == exercise_name

        sets = ex["sets"].to_i
        next if sets.zero?

        mid_reps = midpoint_reps(ex["rep_range"])
        rpe_target = ex["rpe_target"].to_f
        rpe_target = 7.0 if rpe_target.zero?

        # Recalculate with real weight
        exercise_planned = sets.times.sum do
          StressCalculator.set_stress(weight: set_log.weight, reps: mid_reps, rpe: rpe_target)
        end

        # Compute delta from previous estimate (weight=1.0) to real weight
        old_estimate = sets.times.sum do
          StressCalculator.set_stress(weight: 1.0, reps: mid_reps, rpe: rpe_target)
        end

        delta = exercise_planned - old_estimate
        new_allowed = workout_log.allowed_stress + (delta * workout_log.capacity_score)
        workout_log.update!(allowed_stress: new_allowed) if new_allowed > 0
        return
      end
    end
  end

  def midpoint_reps(rep_range)
    return 10 if rep_range.blank?

    parts = rep_range.to_s.split("-").map(&:to_i)
    parts.length == 2 ? (parts[0] + parts[1]) / 2.0 : (parts[0].zero? ? 10 : parts[0])
  end

  def generate_feedback(workout_log, current_rpe)
    ratio = workout_log.stress_ratio
    rpe = current_rpe.to_f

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
end
