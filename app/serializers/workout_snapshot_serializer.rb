class WorkoutSnapshotSerializer
  def self.call(workout_log)
    {
      workout_id: workout_log.id,
      status: workout_log.status,
      actual_stress: workout_log.actual_stress,
      allowed_stress: workout_log.allowed_stress,
      projected_adaptation_score: workout_log.projected_adaptation_score,
      risk_band: workout_log.risk_band,
      policy_caps: workout_log.policy_caps || {},
      exercise_set_logs: serialize_set_logs(workout_log)
    }
  end

  def self.serialize_set_logs(workout_log)
    workout_log.exercise_set_logs.order(:exercise_name, :set_number).map do |set_log|
      {
        id: set_log.id,
        exercise_name: set_log.exercise_name,
        set_number: set_log.set_number,
        weight: set_log.weight,
        reps: set_log.reps,
        rpe: set_log.rpe,
        stress_units: set_log.stress_units,
        muscle_group: set_log.muscle_group,
        movement_pattern: set_log.movement_pattern,
        cap_override: set_log.cap_override || false
      }
    end
  end
  private_class_method :serialize_set_logs
end
