module Api
  class ExerciseSwapsController < BaseController
    def index
      exercise_name = params[:exercise_name]
      service = ExerciseSwapService.new(current_user)
      swaps = service.swaps_for(exercise_name)

      render json: swaps.map { |s|
        {
          name: s.name,
          primary_muscle: s.primary_muscle,
          equipment_type: s.equipment_type,
          movement_pattern: s.movement_pattern
        }
      }
    end
  end
end
