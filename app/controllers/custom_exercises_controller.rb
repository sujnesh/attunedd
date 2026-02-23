class CustomExercisesController < ApplicationController
  before_action :authenticate_user!

  def create
    @custom_exercise = current_user.custom_exercises.build(custom_exercise_params)

    if @custom_exercise.save
      respond_to do |format|
        format.turbo_stream
        format.json { render json: { name: @custom_exercise.name, primary_muscle: @custom_exercise.primary_muscle, equipment_type: @custom_exercise.equipment_type }, status: :created }
      end
    else
      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.replace("custom_exercise_errors", partial: "custom_exercises/errors", locals: { errors: @custom_exercise.errors.full_messages }) }
        format.json { render json: { errors: @custom_exercise.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  private

  def custom_exercise_params
    params.require(:custom_exercise).permit(:name, :primary_muscle, :movement_pattern, :equipment_type)
  end
end
