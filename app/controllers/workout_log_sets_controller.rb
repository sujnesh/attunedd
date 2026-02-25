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
    @exercise_name = params[:exercise_name]
    @next_set_number = params[:set_number].to_i + 1

    maybe_reevaluate_policy

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to workout_log_path(@workout_log) }
    end
  end

  def create_free_form_set
    exercise_name = params[:exercise_name]
    weight = params[:weight]
    reps = params[:reps].to_i
    rpe = params[:rpe].to_f
    rpe = 7.0 if rpe.zero?
    set_number = params[:set_number].to_i
    confirm_override = params[:confirm_override] == "true"

    # Policy cap enforcement
    violation = PolicyEnforcer.check(
      workout_log: @workout_log, exercise_name: exercise_name,
      rpe: rpe, confirm_override: confirm_override
    )

    if violation
      @set_log = nil
      @violation = violation
      swaps = violation.type == :heavy_neural_block ?
        ExerciseCatalog.compatible_swaps(exercise_name).first(3).map(&:name) : []
      @feedback = { type: :blocked, message: violation.message, suggestions: swaps }
      @exercise_name = exercise_name
      @next_set_number = set_number
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to workout_log_path(@workout_log) }
      end
      return
    end

    # Record override
    if confirm_override
      @workout_log.increment!(:session_override_count)
      @workout_log.update!(override_type: "set_override", override_timestamp: Time.current)
    end

    # Compute stress
    stress = if weight.present? && weight.to_f > 0
      StressCalculator.set_stress(weight: weight, reps: reps, rpe: rpe)
    else
      reps * rpe
    end

    # Lookup catalog entry (includes custom exercises)
    entry = ExerciseCatalog.lookup_for_user(exercise_name, current_user)

    @set_log = @workout_log.exercise_set_logs.create!(
      exercise_name: exercise_name,
      set_number: set_number,
      weight: weight.present? ? weight.to_f : nil,
      reps: reps,
      rpe: rpe,
      stress_units: stress,
      muscle_group: entry&.primary_muscle,
      movement_pattern: entry&.movement_pattern,
      cap_override: confirm_override
    )

    @workout_log.update!(actual_stress: @workout_log.cumulative_stress)

    service = FreeFormSessionService.new(current_user)
    @workout_log.reload
    fatigue = service.detect_fatigue(@workout_log, exercise_name)
    @feedback = fatigue || service.generate_feedback(@workout_log, rpe)
    @exercise_name = exercise_name
    @next_set_number = set_number + 1

    maybe_reevaluate_policy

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

  def maybe_reevaluate_policy
    fatigue_detected = @feedback.is_a?(Hash) && @feedback[:type] == :caution && @feedback[:message]&.include?("Fatigue")
    return unless fatigue_detected || @workout_log.stress_ratio > 0.85

    engine = CoachPolicyEngine.new(current_user)
    logged_muscles = @workout_log.exercise_set_logs.where.not(muscle_group: nil).distinct.pluck(:muscle_group)

    policy = engine.evaluate(
      intended_muscles: logged_muscles,
      capacity_score: @workout_log.capacity_score || 1.0,
      fatigue_state: fatigue_detected
    )

    @workout_log.update!(
      projected_adaptation_score: policy.projected_adaptation_score,
      risk_band: policy.risk_band.to_s,
      policy_reasons: policy.reasons,
      policy_caps: policy.suggested_caps
    )
  end
end
