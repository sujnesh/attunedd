class ExerciseSwapsController < ApplicationController
  before_action :authenticate_user!

  def index
    exercise_name = params[:exercise_name]
    service = ExerciseSwapService.new(current_user)
    @swaps = service.swaps_for(exercise_name)

    respond_to do |format|
      format.json { render json: @swaps.map { |s| { name: s.name, primary_muscle: s.primary_muscle, equipment_type: s.equipment_type, movement_pattern: s.movement_pattern } } }
      format.html { render partial: "exercise_swaps/list", locals: { swaps: @swaps, original_name: exercise_name } }
    end
  end
end
