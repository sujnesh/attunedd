class PlansController < ApplicationController
  before_action :authenticate_user!

  def show
    if current_user.guidance_mode?
      redirect_to authenticated_root_path, notice: "Guidance mode uses the dashboard." and return
    end

    @plan = current_user.active_plan

    unless @plan
      redirect_to new_onboarding_path, alert: "Please set up your preferences first." and return
    end

    prefs = current_user.workout_preference

    # A) Weekly Targets Dashboard
    tracker = ComplianceTracker.new(current_user)
    @targets_breakdown = tracker.breakdown
    @compliance_ratio = tracker.compliance_ratio

    # B) Today's Recommendation
    engine = RecommendationEngine.new(current_user)
    @today_recommendation = engine.recommend
    @is_rest = RecommendationEngine::REST_SESSION_TYPES.include?(@today_recommendation.session_type) ||
               @today_recommendation.session_type == "rest"

    # Deduplicated primary muscles from today's Main block
    @today_muscles = if @is_rest
      []
    else
      main_block = @today_recommendation.session_json&.dig("blocks")&.find { |b| b["name"] == "Main" }
      main_block&.fetch("exercises", [])&.filter_map { |ex|
        ExerciseCatalog.lookup(ex["name"])&.primary_muscle
      }&.uniq || []
    end

    # C) Projected Next 48h
    @projections = ProjectionEngine.new(current_user, today_recommendation: @today_recommendation).project

    # D) Past 7-Day History
    @past_sessions = current_user.workout_logs
      .completed
      .where(completed_at: 7.days.ago..)
      .includes(:planned_session, :exercise_set_logs)
      .order(completed_at: :desc)

    # E) Exercise Pool Reference — raw plan_json templates (non-rest only)
    @exercise_pool_templates = @plan.plan_json.select { |t| t.is_a?(Hash) && t["session_type"] != "rest" }
  end
end
