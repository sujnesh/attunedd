module Api
  class ProfileController < BaseController
    # GET /api/profile
    def show
      pref = current_user.workout_preference
      plan = current_user.active_plan

      render json: {
        user: {
          id: current_user.id,
          email: current_user.email
        },
        whoop_connected: current_user.whoop_connected?,
        preferences: pref ? {
          training_type: pref.training_type,
          primary_goal: pref.primary_goal,
          experience_level: pref.experience_level,
          days_per_week: pref.days_per_week,
          equipment: pref.equipment,
          session_minutes: pref.session_minutes
        } : nil,
        plan: plan ? {
          id: plan.id,
          name: plan.name,
          training_type: plan.training_type
        } : nil
      }
    end
  end
end
