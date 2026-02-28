module Api
  class CustomExercisesController < BaseController
    def create
      custom_exercise = current_user.custom_exercises.build(custom_exercise_params)

      if custom_exercise.save
        render json: {
          name: custom_exercise.name,
          primary_muscle: custom_exercise.primary_muscle,
          equipment_type: custom_exercise.equipment_type
        }, status: :created
      else
        render json: { errors: custom_exercise.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def custom_exercise_params
      params.require(:custom_exercise).permit(:name, :primary_muscle, :movement_pattern, :equipment_type)
    end
  end
end
