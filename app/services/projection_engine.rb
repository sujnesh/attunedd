class ProjectionEngine
  Projection = Data.define(:date, :session_type, :coaching_mode, :primary_muscles, :rest_reason)

  def initialize(user, today_recommendation:)
    @user = user
    @plan = user.active_plan
    @prefs = user.workout_preference
    @today_recommendation = today_recommendation
  end

  def project
    return [] unless @plan
    return [] if @prefs&.training_type == "running"

    state = simulate_today_completed
    projections = []

    # Day 1: tomorrow
    day1 = project_day(state, Date.tomorrow)
    projections << day1

    # Day 2: day after tomorrow — advance state if day 1 was training
    if day1.rest_reason.nil?
      advance_state!(state, day1)
    end

    day2 = project_day(state, Date.current + 2.days)
    projections << day2

    projections
  end

  private

  # Build projected state after today's session completes as prescribed
  def simulate_today_completed
    tracker = ComplianceTracker.new(@user)
    deficits = compute_current_deficits(tracker)
    recently_trained = recently_trained_muscles
    capacity = current_capacity
    rolling_stress = current_rolling_stress
    stress_baseline = current_stress_baseline

    # If today is a training session, simulate its completion
    unless rest_session?(@today_recommendation.session_type)
      today_muscles = today_main_muscles
      today_sets = count_today_sets

      # Reduce deficits by today's planned sets
      today_sets.each do |muscle, sets|
        deficits[muscle] = (deficits[muscle] || 0) - sets
      end

      # Add today's muscles to recently trained
      recently_trained = recently_trained | today_muscles.to_set

      # Add today's planned stress to rolling stress
      rolling_stress += StressCalculator.planned_stress(@today_recommendation.session_json)
    end

    # Project capacity dampened toward neutral
    projected_capacity = (0.7 * capacity + 0.3 * 1.0).clamp(0.85, 1.1)

    {
      deficits: deficits,
      recently_trained: recently_trained,
      capacity: projected_capacity,
      rolling_stress: rolling_stress,
      stress_baseline: stress_baseline
    }
  end

  def project_day(state, date)
    rest = check_projected_rest_triggers(state)

    if rest
      return Projection.new(
        date: date,
        session_type: rest[:type],
        coaching_mode: "maintain",
        primary_muscles: [],
        rest_reason: rest[:reason]
      )
    end

    # Select highest-deficit muscles not recently trained
    muscles = select_projected_muscles(state)
    session_type = infer_projected_session_type(muscles)
    coaching_mode = derive_coaching_mode(state[:capacity])

    Projection.new(
      date: date,
      session_type: session_type,
      coaching_mode: coaching_mode,
      primary_muscles: muscles,
      rest_reason: nil
    )
  end

  def advance_state!(state, projection)
    # Reduce deficits by ~4 sets per projected muscle
    projection.primary_muscles.each do |muscle|
      state[:deficits][muscle] = (state[:deficits][muscle] || 0) - 4
    end

    # Add projected muscles to recently trained
    state[:recently_trained] = state[:recently_trained] | projection.primary_muscles.to_set

    # Add approximate stress (use a moderate estimate)
    state[:rolling_stress] += 50.0

    # Dampen capacity further toward neutral
    state[:capacity] = (0.7 * state[:capacity] + 0.3 * 1.0).clamp(0.85, 1.1)
  end

  # --- Rest Triggers (mirrored from RecommendationEngine) ---

  def check_projected_rest_triggers(state)
    # Capacity too low
    if state[:capacity] < 0.75
      type = state[:capacity] < 0.70 ? "full_rest" : "active_recovery"
      return { type: type, reason: "Projected low capacity (#{(state[:capacity] * 100).round}%)" }
    end

    # Rolling stress spike
    baseline = state[:stress_baseline]
    if baseline > 0 && (state[:rolling_stress] / baseline) > 1.25
      return { type: "active_recovery", reason: "Projected training stress above baseline" }
    end

    # All major muscle deficits met
    if all_projected_targets_met?(state[:deficits])
      return { type: "full_rest", reason: "All weekly targets projected to be met" }
    end

    nil
  end

  def all_projected_targets_met?(deficits)
    major_groups = %w[chest back quads hamstrings glutes]
    major_deficits = deficits.select { |m, _| major_groups.include?(m) }
    return false if major_deficits.empty?

    major_deficits.all? { |_, deficit| deficit <= 0 }
  end

  # --- Muscle Selection ---

  def select_projected_muscles(state)
    # Pick top 3-4 highest-deficit muscles not recently trained
    candidates = state[:deficits]
      .select { |_, deficit| deficit > 0 }
      .reject { |muscle, _| state[:recently_trained].include?(muscle) }
      .sort_by { |_, deficit| -deficit }
      .map(&:first)
      .first(4)

    # If all muscles recently trained, just pick highest deficit regardless
    if candidates.empty?
      candidates = state[:deficits]
        .select { |_, deficit| deficit > 0 }
        .sort_by { |_, deficit| -deficit }
        .map(&:first)
        .first(4)
    end

    candidates
  end

  def infer_projected_session_type(muscles)
    upper = %w[chest back front_delts side_delts rear_delts biceps triceps]
    lower = %w[quads hamstrings glutes calves]

    upper_count = muscles.count { |m| upper.include?(m) }
    lower_count = muscles.count { |m| lower.include?(m) }

    if upper_count > 0 && lower_count > 0
      "full_body"
    elsif upper_count > lower_count
      push_muscles = %w[chest front_delts side_delts triceps]
      pull_muscles = %w[back rear_delts biceps]
      push_count = muscles.count { |m| push_muscles.include?(m) }
      pull_count = muscles.count { |m| pull_muscles.include?(m) }

      if push_count > pull_count * 2
        "push"
      elsif pull_count > push_count * 2
        "pull"
      else
        "upper"
      end
    elsif lower_count > 0
      "legs"
    else
      "full_body"
    end
  end

  def derive_coaching_mode(capacity)
    if capacity > 1.05
      "push"
    elsif capacity < 0.85
      "fatigue_management"
    else
      "maintain"
    end
  end

  # --- State Helpers ---

  def compute_current_deficits(tracker)
    targets = WeeklyTargets.for(
      training_type: @prefs&.training_type,
      primary_goal: @prefs&.primary_goal
    )

    actual = actual_weekly_sets
    targets.each_with_object({}) do |(muscle, target), deficits|
      deficits[muscle] = target - (actual[muscle] || 0)
    end
  end

  def actual_weekly_sets
    ExerciseSetLog
      .joins(:workout_log)
      .where(workout_logs: { user_id: @user.id, status: :completed })
      .where(workout_logs: { completed_at: 7.days.ago.. })
      .where.not(muscle_group: nil)
      .group(:muscle_group)
      .count
  end

  def recently_trained_muscles
    ExerciseSetLog
      .joins(:workout_log)
      .where(workout_logs: { user_id: @user.id })
      .where(workout_logs: { completed_at: 48.hours.ago.. })
      .where.not(muscle_group: nil)
      .distinct
      .pluck(:muscle_group)
      .to_set
  end

  def current_capacity
    CapacityCalculator.for_user(@user).capacity_score
  end

  def current_rolling_stress
    @user.workout_logs
      .completed
      .where(completed_at: 7.days.ago..)
      .sum(:actual_stress)
  end

  def current_stress_baseline
    past_stress = @user.workout_logs
      .completed
      .where(completed_at: 5.weeks.ago..1.week.ago)
      .sum(:actual_stress)

    avg = past_stress / 4.0
    return avg if avg > 0

    # Fallback: sum planned_stress across all plan_json templates
    @plan.plan_json.sum { |template| StressCalculator.planned_stress(template) }
  end

  def today_main_muscles
    session_json = @today_recommendation.session_json
    return [] unless session_json.is_a?(Hash)

    main_block = session_json["blocks"]&.find { |b| b["name"] == "Main" }
    return [] unless main_block

    main_block["exercises"]&.filter_map { |ex|
      ExerciseCatalog.lookup(ex["name"])&.primary_muscle
    }&.uniq || []
  end

  def count_today_sets
    session_json = @today_recommendation.session_json
    return {} unless session_json.is_a?(Hash)

    counts = Hash.new(0)
    session_json["blocks"]&.each do |block|
      next if %w[Warmup Cooldown].include?(block["name"])

      block["exercises"]&.each do |ex|
        entry = ExerciseCatalog.lookup(ex["name"])
        next unless entry && ex["sets"]

        counts[entry.primary_muscle] += ex["sets"].to_i
      end
    end
    counts
  end

  def rest_session?(session_type)
    RecommendationEngine::REST_SESSION_TYPES.include?(session_type) || session_type == "rest"
  end
end
