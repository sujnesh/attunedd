class ComplianceTracker
  def initialize(user)
    @user = user
    @prefs = user.workout_preference
  end

  def compliance_ratio
    return 0.0 if targets.empty?

    total_target = targets.values.sum.to_f
    total_actual = actual_sets.values.sum.to_f
    return 0.0 if total_target.zero?

    (total_actual / total_target).clamp(0.0, 2.0)
  end

  def status
    ratio = compliance_ratio
    if ratio >= 0.80
      :on_track
    elsif ratio >= 0.60
      :warning
    else
      :critical
    end
  end

  def breakdown
    targets.map do |muscle, target|
      actual = actual_sets[muscle] || 0
      ratio = target.zero? ? 0.0 : actual.to_f / target
      { muscle: muscle, target: target, actual: actual, ratio: ratio }
    end
  end

  private

  def targets
    @targets ||= WeeklyTargets.for(
      training_type: @prefs&.training_type,
      primary_goal: @prefs&.primary_goal,
      overrides: @user.active_plan&.custom_weekly_targets
    )
  end

  def actual_sets
    @actual_sets ||= ExerciseSetLog
      .joins(:workout_log)
      .where(workout_logs: { user_id: @user.id, status: :completed })
      .where(workout_logs: { completed_at: 7.days.ago.. })
      .where.not(muscle_group: nil)
      .group(:muscle_group)
      .count
  end
end
