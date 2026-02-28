module Api
  class OnboardingController < BaseController
    # POST /api/onboarding/preferences
    def create
      pref = current_user.workout_preference || current_user.build_workout_preference

      if pref.update(preference_params)
        render json: {
          preferences: {
            training_type: pref.training_type,
            primary_goal: pref.primary_goal,
            experience_level: pref.experience_level,
            days_per_week: pref.days_per_week,
            equipment: pref.equipment,
            session_minutes: pref.session_minutes
          }
        }, status: pref.previously_new_record? ? :created : :ok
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
        :session_minutes
      )
    end
  end
end
