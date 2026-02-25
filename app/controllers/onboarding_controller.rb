class OnboardingController < ApplicationController
  before_action :authenticate_user!

  STEPS = %w[training_mode preferences import processing].freeze

  def new
    @step = current_step
    case @step
    when "training_mode"
      nil # no setup needed
    when "preferences"
      @preference = current_user.workout_preference || current_user.build_workout_preference
    when "import"
      redirect_to new_onboarding_path(step: "processing") and return if skip_import?
    when "processing"
      process_onboarding!
      return
    end

    render :new
  end

  def create
    save_step
  end

  def update
    save_step
  end

  private

  def current_step
    step = params[:step]
    STEPS.include?(step) ? step : STEPS.first
  end

  def save_step
    case current_step
    when "training_mode"
      save_training_mode
    when "preferences"
      save_preferences
    when "import"
      save_import
    end
  end

  def save_training_mode
    if params[:training_mode].present?
      current_user.update!(training_mode: params[:training_mode])
      redirect_to new_onboarding_path(step: "preferences")
    else
      redirect_to new_onboarding_path(step: "training_mode"), alert: "Please select a training mode"
    end
  end

  def save_preferences
    @preference = current_user.workout_preference || current_user.build_workout_preference
    @preference.assign_attributes(preference_params)

    if @preference.save
      next_step = skip_import? ? "processing" : "import"
      redirect_to new_onboarding_path(step: next_step)
    else
      @step = "preferences"
      render :new, status: :unprocessable_entity
    end
  end

  def save_import
    session[:import_text] = params[:import_text]
    redirect_to new_onboarding_path(step: "processing")
  end

  def process_onboarding!
    # Idempotency: skip if already onboarded
    if current_user.training_mode == "guidance_mode" || current_user.plans.exists?
      redirect_to authenticated_root_path and return
    end

    case current_user.training_mode
    when "clean_slate"
      PlanGenerator.new(current_user).generate!
    when "import_recent_workouts"
      PlanGenerator.new(current_user).generate!
      if session[:import_text].present?
        begin
          WorkoutImportService.new(current_user, session.delete(:import_text)).call
        rescue StandardError => e
          Rails.logger.error("[Onboarding] Workout import failed: #{e.message}")
          flash[:alert] = "We couldn't parse your workouts, but your plan is ready."
        end
      end
    when "import_existing_plan"
      if session[:import_text].present?
        begin
          PlanImportService.new(current_user, session.delete(:import_text)).call
        rescue StandardError => e
          Rails.logger.error("[Onboarding] Plan import failed: #{e.message}")
          PlanGenerator.new(current_user).generate!
          flash[:alert] = "We couldn't parse your plan, so we generated one from your preferences."
        end
      else
        PlanGenerator.new(current_user).generate!
      end
    when "guidance_mode"
      # No plan needed — guidance mode users go straight to dashboard
    end

    redirect_to authenticated_root_path, notice: flash[:alert] ? nil : "You're all set!"
  end

  def skip_import?
    current_user.clean_slate? || current_user.guidance_mode?
  end

  def preference_params
    params.require(:workout_preference).permit(
      :days_per_week, :training_type, :session_minutes,
      :experience_level, :equipment, :constraints, :primary_goal
    )
  end
end
