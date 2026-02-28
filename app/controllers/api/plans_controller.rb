module Api
  class PlansController < BaseController
    # GET /api/plans/current
    def current
      plan = current_user.active_plan

      unless plan
        render json: { plan: nil, week: [] }
        return
      end

      resolver = SessionResolver.new(plan)
      week_start = Date.current.beginning_of_week(:monday)
      week_dates = (0..6).map { |i| week_start + i.days }

      week = week_dates.map do |date|
        day_data = resolver.peek(date)
        serialize_day(day_data, date)
      end

      render json: {
        plan: serialize_plan(plan),
        week: week
      }
    end

    private

    def serialize_plan(plan)
      {
        id: plan.id,
        name: plan.name,
        training_type: plan.training_type,
        starts_on: plan.starts_on.iso8601,
        active: plan.active
      }
    end

    def serialize_day(day_data, date)
      if day_data.is_a?(PlannedSession)
        log = day_data.completed_workout_log || day_data.active_workout_log
        {
          date: date.iso8601,
          session_id: day_data.id,
          session_type: day_data.session_type,
          rest_day: day_data.rest_day?,
          blocks: day_data.rest_day? ? [] : day_data.session_json["blocks"],
          workout_status: log&.status,
          today: date == Date.current
        }
      else
        # Raw template hash from plan_json (no PlannedSession record yet)
        session_type = day_data["session_type"]
        rest = session_type == "rest"
        {
          date: date.iso8601,
          session_id: nil,
          session_type: session_type,
          rest_day: rest,
          blocks: rest ? [] : day_data["blocks"],
          workout_status: nil,
          today: date == Date.current
        }
      end
    end
  end
end
