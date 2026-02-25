class DashboardController < ApplicationController
  before_action :authenticate_user!

  def show
    unless current_user.onboarded?
      redirect_to new_onboarding_path and return
    end

    if current_user.guidance_mode?
      show_guidance
      return
    end

    @plan = current_user.active_plan
    engine = RecommendationEngine.new(current_user)
    @recommendation = engine.recommend
    @today_session = engine.resolve(Date.current)
    @coaching_mode = @recommendation.coaching_mode
    @compliance_ratio = @recommendation.compliance_ratio
    @rest_reason = @recommendation.rest_reason
    @is_rest = RecommendationEngine::REST_SESSION_TYPES.include?(@recommendation.session_type)

    @capacity_score = CapacityCalculator.for_user(current_user).capacity_score

    if @today_session && !@is_rest && !@today_session.rest_day?
      muscles = CoachPolicyEngine.intended_muscles_from_session(@today_session.session_json)
      has_heavy = CoachPolicyEngine.session_has_heavy_neural?(@today_session.session_json)
      @coach_decision = CoachDecisionPresenter.new(
        user: current_user,
        intended_muscles: muscles,
        capacity_score: @capacity_score,
        session_has_heavy_neural: has_heavy
      )
    end

    tracker = ComplianceTracker.new(current_user)
    @top_deficits = tracker.breakdown
      .select { |b| b[:target] > 0 && b[:actual] < b[:target] }
      .sort_by { |b| -(b[:target] - b[:actual]).to_f / b[:target] }
      .first(3)

    @coaching_description = case @coaching_mode
      when "push" then "Capacity is high — extra volume added"
      when "maintain" then "Steady state — standard session"
      when "fatigue_management" then "Managing fatigue — reduced volume and intensity"
      end

    unless @is_rest || @today_session.rest_day?
      @active_workout_log = @today_session.active_workout_log
      @completed_workout_log = @today_session.completed_workout_log

      main_block = @today_session.session_json.dig("blocks")&.find { |b| b["name"] == "Main" }
      @session_muscles = (main_block&.dig("exercises") || []).filter_map do |ex|
        ExerciseCatalog.lookup(ex["name"])&.primary_muscle
      end.uniq
    end

    @override_warning = current_user.workout_logs.where(override_flag: true, started_at: 14.days.ago..).count >= 3

    @whoop_connected = current_user.whoop_connected?
    @latest_cycle = current_user.latest_recovery
    @latest_sleep = current_user.latest_sleep
    @whoop_connection = current_user.whoop_connection
  end

  private

  def show_guidance
    @capacity_score = CapacityCalculator.for_user(current_user).capacity_score

    @coach_decision = CoachDecisionPresenter.new(user: current_user, capacity_score: @capacity_score)

    @whoop_connected = current_user.whoop_connected?
    @latest_cycle = current_user.latest_recovery
    @latest_sleep = current_user.latest_sleep
    @whoop_connection = current_user.whoop_connection

    prefs = current_user.workout_preference
    base_targets = WeeklyTargets.for(
      training_type: prefs&.training_type,
      primary_goal: prefs&.primary_goal
    )

    actual_sets = ExerciseSetLog
      .joins(:workout_log)
      .where(workout_logs: { user_id: current_user.id, status: :completed })
      .where(workout_logs: { completed_at: 7.days.ago.. })
      .where.not(muscle_group: nil)
      .group(:muscle_group)
      .count

    @deficits = base_targets.map do |muscle, target|
      actual = actual_sets[muscle] || 0
      { muscle: muscle, target: target, actual: actual, deficit: target - actual, ratio: target.zero? ? 0.0 : actual.to_f / target }
    end.select { |d| d[:deficit] > 0 }.sort_by { |d| -d[:deficit] }.first(5)

    @recent_logs = current_user.workout_logs.completed.recent.limit(5)

    @active_log = current_user.workout_logs.in_progress.recent.first

    render "dashboard/guidance"
  end
end
