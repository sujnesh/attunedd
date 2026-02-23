class WorkoutLogsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_workout_log, only: [:show, :complete, :abandon]

  def create
    planned_session = PlannedSession.find(params[:planned_session_id])

    unless planned_session.user == current_user
      redirect_to authenticated_root_path, alert: "Not authorized" and return
    end

    service = SessionControllerService.new(current_user, planned_session)
    workout_log = service.start_workout

    redirect_to workout_log_path(workout_log)
  end

  def show
    @session_json = @workout_log.planned_session.session_json
    @exercise_set_logs = @workout_log.exercise_set_logs.order(:exercise_name, :set_number)
    @feedback = nil
  end

  def complete
    service = SessionControllerService.new(current_user, @workout_log.planned_session)
    service.complete_workout(@workout_log)

    redirect_to authenticated_root_path, notice: "Workout completed!"
  end

  def abandon
    service = SessionControllerService.new(current_user, @workout_log.planned_session)
    service.abandon_workout(@workout_log)

    redirect_to authenticated_root_path, notice: "Workout abandoned."
  end

  def override_rest
    plan = current_user.active_plan
    unless plan
      redirect_to authenticated_root_path, alert: "No active plan" and return
    end

    engine = RecommendationEngine.new(current_user)
    result = engine.override_rest

    planned_session = plan.planned_sessions.find_or_create_by!(date: Date.current) do |session|
      session.session_type = result.session_type
      session.session_json = result.session_json
    end

    # Update session_json if it was a rest day
    if planned_session.rest_day?
      planned_session.update!(session_type: result.session_type, session_json: result.session_json)
    end

    service = SessionControllerService.new(current_user, planned_session)
    workout_log = service.start_workout_with_override

    override_count = current_user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count
    if override_count >= 3
      flash[:warning] = "You've overridden rest #{override_count} times in 14 days. Consider taking a full rest day soon."
    end

    redirect_to workout_log_path(workout_log)
  end

  private

  def set_workout_log
    @workout_log = current_user.workout_logs.find(params[:id])
  end
end
