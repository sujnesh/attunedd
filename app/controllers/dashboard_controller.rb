class DashboardController < ApplicationController
  before_action :authenticate_user!

  def show
    unless current_user.onboarded?
      redirect_to new_onboarding_path and return
    end

    @plan = current_user.active_plan
    engine = RecommendationEngine.new(current_user)
    @recommendation = engine.recommend
    @today_session = engine.resolve(Date.current)
    @coaching_mode = @recommendation.coaching_mode
    @compliance_ratio = @recommendation.compliance_ratio
    @rest_reason = @recommendation.rest_reason
    @is_rest = RecommendationEngine::REST_SESSION_TYPES.include?(@recommendation.session_type)

    unless @is_rest || @today_session.rest_day?
      @active_workout_log = @today_session.active_workout_log
      @completed_workout_log = @today_session.completed_workout_log
    end

    @override_warning = current_user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count >= 3

    @whoop_connected = current_user.whoop_connected?
    @latest_cycle = current_user.latest_recovery
    @latest_sleep = current_user.latest_sleep
    @whoop_connection = current_user.whoop_connection
  end
end
