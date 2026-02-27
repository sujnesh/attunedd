class WorkoutLogSetsController < ApplicationController
  before_action :authenticate_user!

  def create
    @workout_log = current_user.workout_logs.find(params[:workout_log_id])

    if @workout_log.planned_session.nil?
      create_free_form_set
    else
      create_planned_set
    end
  end

  def parse
    @workout_log = current_user.workout_logs.find(params[:workout_log_id])
    parser = WorkoutParser::Parser.new(user: current_user)
    @parse_result = parser.call(params[:raw_input])

    respond_to do |format|
      format.turbo_stream
      format.json { render json: parse_result_json }
    end
  end

  private

  def create_planned_set
    service = SessionControllerService.new(current_user, @workout_log.planned_session)
    result = service.log_set(
      @workout_log,
      exercise_name: params[:exercise_name],
      set_number: params[:set_number],
      weight: params[:weight],
      reps: params[:reps],
      rpe: params[:rpe],
      block_name: params[:block_name],
      exercise_index: params[:exercise_index],
      confirm_override: params[:confirm_override] == "true"
    )

    @set_log = result[:set_log]
    @violation = result[:violation]
    @feedback = result[:feedback]
    @workout_log.reload
    @snapshot = WorkoutSnapshotSerializer.call(@workout_log)
    @exercise_name = params[:exercise_name]
    @next_set_number = params[:set_number].to_i + 1

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to workout_log_path(@workout_log) }
    end
  end

  def create_free_form_set
    service = FreeFormSessionService.new(current_user)
    result = service.log_set(
      @workout_log,
      exercise_name: params[:exercise_name],
      set_number: params[:set_number],
      weight: params[:weight],
      reps: params[:reps],
      rpe: params[:rpe],
      confirm_override: params[:confirm_override] == "true"
    )

    @set_log = result[:set_log]
    @violation = result[:violation]
    @feedback = result[:feedback]
    @workout_log.reload
    @snapshot = WorkoutSnapshotSerializer.call(@workout_log)
    @exercise_name = params[:exercise_name]
    @next_set_number = (params[:set_number].to_i) + 1

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to workout_log_path(@workout_log) }
    end
  end

  def parse_result_json
    {
      valid: @parse_result.valid?,
      exercise: @parse_result.exercise,
      sets: @parse_result.sets.map { |s| { weight: s.weight, reps: s.reps, rpe: s.rpe } },
      unit: @parse_result.unit,
      confidence: @parse_result.confidence,
      layer: @parse_result.layer,
      raw_input: @parse_result.raw_input
    }
  end
end
