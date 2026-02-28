module Api
  class WorkoutLogsController < BaseController
    def index
      page = (params[:page] || 1).to_i
      per_page = 20

      logs = current_user.workout_logs
        .completed
        .recent
        .includes(:exercise_set_logs)
        .offset((page - 1) * per_page)
        .limit(per_page + 1)

      has_more = logs.size > per_page
      logs = logs.first(per_page)

      render json: {
        workouts: logs.map { |log| serialize_log(log) },
        page: page,
        has_more: has_more
      }
    end

    def show
      log = current_user.workout_logs.completed.find(params[:id])

      render json: {
        workout: serialize_log(log)
      }
    end

    private

    def serialize_log(log)
      {
        id: log.id,
        status: log.status,
        coaching_mode: log.coaching_mode,
        actual_stress: log.actual_stress&.round(1),
        allowed_stress: log.allowed_stress&.round(1),
        started_at: log.started_at&.iso8601,
        completed_at: log.completed_at&.iso8601,
        risk_band: log.risk_band,
        exercise_sets: log.exercise_set_logs.order(:set_number).map { |s| serialize_set(s) }
      }
    end

    def serialize_set(s)
      {
        exercise_name: s.exercise_name,
        set_number: s.set_number,
        weight: s.weight,
        reps: s.reps,
        rpe: s.rpe,
        stress_units: s.stress_units&.round(1),
        cap_override: s.cap_override || false
      }
    end
  end
end
