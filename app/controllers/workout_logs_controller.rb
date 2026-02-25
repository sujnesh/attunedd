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

    persist_policy!(workout_log, planned_session.session_json)

    redirect_to workout_log_path(workout_log)
  end

  def show
    @free_form = @workout_log.planned_session.nil?

    if @free_form
      @exercise_set_logs = @workout_log.exercise_set_logs.order(:exercise_name, :set_number)
      @feedback = nil
      @muscle_filter = session.delete(:free_form_muscle_filter)
    else
      @session_json = @workout_log.planned_session.session_json
      @exercise_set_logs = @workout_log.exercise_set_logs.order(:exercise_name, :set_number)
      @feedback = nil
    end

    @policy_score = @workout_log.projected_adaptation_score
    @risk_band = @workout_log.risk_band
    @policy_reasons = @workout_log.policy_reasons || []
  end

  def complete
    if @workout_log.planned_session.present?
      service = SessionControllerService.new(current_user, @workout_log.planned_session)
      service.complete_workout(@workout_log)
    else
      @workout_log.update!(
        actual_stress: @workout_log.cumulative_stress,
        completed_at: Time.current,
        status: :completed
      )
    end

    redirect_to authenticated_root_path, notice: "Workout completed!"
  end

  def abandon
    if @workout_log.planned_session.present?
      service = SessionControllerService.new(current_user, @workout_log.planned_session)
      service.abandon_workout(@workout_log)
    else
      @workout_log.update!(
        actual_stress: @workout_log.cumulative_stress,
        completed_at: Time.current,
        status: :abandoned
      )
    end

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

    persist_policy!(workout_log, planned_session.session_json)

    override_count = current_user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count
    if override_count >= 3
      flash[:warning] = "You've overridden rest #{override_count} times in 14 days. Consider taking a full rest day soon."
    end

    redirect_to workout_log_path(workout_log)
  end

  def start_free
    # Return existing in-progress free-form log if one exists
    existing = current_user.workout_logs.in_progress.where(planned_session_id: nil).first
    if existing
      persist_policy!(existing)
      redirect_to workout_log_path(existing) and return
    end

    capacity = CapacityCalculator.for_user(current_user).capacity_score
    service = FreeFormSessionService.new(current_user)
    allowed = service.compute_allowed_stress(capacity)

    workout_log = current_user.workout_logs.create!(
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

    session[:free_form_muscle_filter] = params[:muscle] if params[:muscle].present?

    redirect_to workout_log_path(workout_log)
  end

  private

  def set_workout_log
    @workout_log = current_user.workout_logs.find(params[:id])
  end

  def persist_policy!(workout_log, session_json = nil)
    engine = CoachPolicyEngine.new(current_user)
    muscles = session_json ? CoachPolicyEngine.intended_muscles_from_session(session_json) : []
    has_heavy = session_json ? CoachPolicyEngine.session_has_heavy_neural?(session_json) : false
    capacity = workout_log.capacity_score || 1.0

    policy = engine.evaluate(
      intended_muscles: muscles,
      capacity_score: capacity,
      session_has_heavy_neural: has_heavy
    )

    workout_log.update!(
      projected_adaptation_score: policy.projected_adaptation_score,
      risk_band: policy.risk_band.to_s,
      policy_reasons: policy.reasons,
      policy_caps: policy.suggested_caps,
      override_count_snapshot: current_user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count
    )
  end
end
