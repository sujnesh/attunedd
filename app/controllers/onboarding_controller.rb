class OnboardingController < ApplicationController
  before_action :authenticate_user!

  def new
    @preference = current_user.workout_preference || current_user.build_workout_preference
  end

  def create
    @preference = current_user.workout_preference || current_user.build_workout_preference
    @preference.assign_attributes(preference_params)

    if @preference.save
      PlanGenerator.new(current_user).generate!
      redirect_to authenticated_root_path, notice: "Your workout plan is ready!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def preference_params
    params.require(:workout_preference).permit(
      :days_per_week, :training_type, :session_minutes,
      :experience_level, :equipment, :constraints, :primary_goal
    )
  end
end
