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
      exercise_index: params[:exercise_index]
    )

    @set_log = result[:set_log]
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
      movement_pattern: entry&.movement_pattern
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
