module Api
  class OnboardingController < BaseController
    MATERIAL_FIELDS = %w[training_type primary_goal days_per_week equipment].freeze

    # POST /api/onboarding/preferences
    def create
      pref = current_user.workout_preference || current_user.build_workout_preference
      first_time = pref.new_record?

      # Update demographics on user if provided
      if params[:demographics].present?
        current_user.update(demographics_params)
      end

      if pref.update(preference_params)
        generate_plan = first_time || material_change?(pref)
        plan = PlanGenerator.new(current_user.reload).generate! if generate_plan

        render json: {
          preferences: serialize_preferences(pref),
          plan_generated: generate_plan,
          plan: plan ? serialize_plan(plan) : nil
        }, status: first_time ? :created : :ok
      else
        render json: { errors: pref.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def preference_params
      params.require(:preferences).permit(
        :training_type,
        :primary_goal,
        :experience_level,
        :days_per_week,
        :equipment,
        :session_minutes,
        :training_history,
        current_lifts: %i[bench squat deadlift unit]
      )
    end

    def demographics_params
      params.require(:demographics).permit(:age, :gender, :height_cm, :weight_kg)
    end

    def material_change?(pref)
      (pref.saved_changes.keys & MATERIAL_FIELDS).any?
    end

    def serialize_preferences(pref)
      {
        training_type: pref.training_type,
        primary_goal: pref.primary_goal,
        experience_level: pref.experience_level,
        days_per_week: pref.days_per_week,
        equipment: pref.equipment,
        session_minutes: pref.session_minutes
      }
    end

    def serialize_plan(plan)
      {
        id: plan.id,
        name: plan.name,
        training_type: plan.training_type,
        starts_on: plan.starts_on.iso8601,
        active: plan.active
      }
    end
  end
end
