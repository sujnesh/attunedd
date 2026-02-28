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
        session = resolver.resolve(date)
        serialize_day(session, date)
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

    def serialize_day(session, date)
      log = session.completed_workout_log || session.active_workout_log

      {
        date: date.iso8601,
        session_id: session.id,
        session_type: session.session_type,
        rest_day: session.rest_day?,
        blocks: session.rest_day? ? [] : session.session_json["blocks"],
        workout_status: log&.status,
        today: date == Date.current
      }
    end
  end
end
