class PlansController < ApplicationController
  before_action :authenticate_user!

  def show
    @plan = current_user.active_plan

    unless @plan
      redirect_to new_onboarding_path, alert: "Please set up your preferences first." and return
    end

    prefs = current_user.workout_preference

    # A) Weekly Targets Dashboard
    targets = WeeklyTargets.for(training_type: prefs.training_type, primary_goal: prefs.primary_goal)
    tracker = ComplianceTracker.new(current_user)
    @targets_breakdown = tracker.breakdown
    @compliance_ratio = tracker.compliance_ratio

    # B) Exercise Pool Reference — raw plan_json templates (non-rest only)
    @exercise_pool_templates = @plan.plan_json.select { |t| t.is_a?(Hash) && t["session_type"] != "rest" }

    # C) Weekly Reality Grid — Mon-Sun with actual data
    @week_start = Date.current.beginning_of_week(:monday)
    engine = RecommendationEngine.new(current_user)

    @week_days = (0..6).map do |i|
      date = @week_start + i.days
      planned_session = @plan.planned_sessions.find_by(date: date)

      completed_log = planned_session&.workout_logs&.completed&.order(completed_at: :desc)&.first
      active_log = planned_session&.workout_logs&.in_progress&.order(started_at: :desc)&.first

      # Determine muscle bias from completed workout
      muscle_bias = nil
      if completed_log
        top_muscle = completed_log.exercise_set_logs
          .where.not(muscle_group: nil)
          .group(:muscle_group)
          .count
          .max_by { |_, count| count }
        muscle_bias = top_muscle&.first&.titleize
      end

      status = if date > Date.current
        :upcoming
      elsif date == Date.current
        if completed_log
          :completed
        elsif active_log
          :in_progress
        else
          :recommended
        end
      else # past
        if completed_log
          :completed
        elsif planned_session&.rest_day? || planned_session.nil?
          :rest
        else
          :missed
        end
      end

      # For today, get the recommendation
      session_type_label = if date == Date.current && status == :recommended
        result = engine.recommend
        result.session_type.titleize.gsub("_", " ")
      elsif completed_log
        completed_log.planned_session.session_type.titleize.gsub("_", " ")
      elsif planned_session
        planned_session.session_type.titleize.gsub("_", " ")
      else
        "Rest"
      end

      {
        date: date,
        day_name: date.strftime("%A"),
        status: status,
        session_type: session_type_label,
        muscle_bias: muscle_bias,
        actual_stress: completed_log&.actual_stress&.round,
        workout_log: completed_log || active_log
      }
    end
  end
end
