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

      # Generate rationale for today
      today_rationale = nil
      if Date.current >= week_start && Date.current <= week_start + 6.days
        today_data = resolver.peek(Date.current)
        is_rest = today_data.is_a?(PlannedSession) ? today_data.rest_day? : today_data["session_type"] == "rest"

        if is_rest
          today_rationale = "Rest day. Recovery is when your body adapts and gets stronger."
        else
          engine = RecommendationEngine.new(current_user)
          result = engine.recommend
          today_rationale = result.session_rationale
        end
      end

      week = week_dates.map do |date|
        day_data = resolver.peek(date)
        is_today = date == Date.current
        serialize_day(day_data, date, rationale: is_today ? today_rationale : nil)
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

    def serialize_day(day_data, date, rationale: nil)
      if day_data.is_a?(PlannedSession)
        log = day_data.completed_workout_log || day_data.active_workout_log
        blocks = day_data.rest_day? ? [] : enrich_blocks(day_data.session_json["blocks"])
        {
          date: date.iso8601,
          session_id: day_data.id,
          session_type: day_data.session_type,
          rest_day: day_data.rest_day?,
          blocks: blocks,
          workout_status: log&.status,
          today: date == Date.current,
          rationale: rationale
        }
      else
        session_type = day_data["session_type"]
        rest = session_type == "rest"
        {
          date: date.iso8601,
          session_id: nil,
          session_type: session_type,
          rest_day: rest,
          blocks: rest ? [] : enrich_blocks(day_data["blocks"]),
          workout_status: nil,
          today: date == Date.current,
          rationale: rationale
        }
      end
    end

    def enrich_blocks(blocks)
      return blocks unless blocks.is_a?(Array)

      blocks.map do |block|
        exercises = (block["exercises"] || []).map do |ex|
          enriched = ex.dup
          name = ex["name"]
          if name && ex["sets"] # strength exercise, not cardio/warmup
            enriched["description"] = ExerciseCatalog.description(name)
            enriched["coaching_tip"] = ExerciseCatalog.coaching_tip(name)
          end
          enriched
        end
        block.merge("exercises" => exercises)
      end
    end
  end
end
