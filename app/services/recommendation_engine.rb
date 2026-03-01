class RecommendationEngine
  Result = Data.define(:session_type, :session_json, :coaching_mode, :rest_reason, :compliance_ratio, :session_rationale)

  REST_TEMPLATES = {
    "full_rest" => {
      "session_type" => "full_rest",
      "blocks" => []
    },
    "active_recovery" => {
      "session_type" => "active_recovery",
      "blocks" => [
        { "name" => "Main", "exercises" => [
          { "name" => "Walk", "duration_minutes" => 20, "zone" => "Zone 1", "notes" => "Easy pace, keep HR low" },
          { "name" => "Foam Rolling", "duration_minutes" => 10, "notes" => "Focus on sore areas, 30s per muscle group" }
        ] }
      ]
    },
    "mobility_session" => {
      "session_type" => "mobility_session",
      "blocks" => [
        { "name" => "Main", "exercises" => [
          { "name" => "Mobility Flow", "duration_minutes" => 15, "notes" => "Hip circles, shoulder dislocates, cat-cow, world's greatest stretch" },
          { "name" => "Static Stretching", "duration_minutes" => 10, "notes" => "Hold each stretch 30-60s, focus on tight areas" }
        ] }
      ]
    }
  }.freeze

  REST_SESSION_TYPES = %w[full_rest active_recovery mobility_session].freeze

  def initialize(user)
    @user = user
    @plan = user.active_plan
    @prefs = user.workout_preference
  end

  def recommend
    return rest_result("full_rest", "No active plan") unless @plan

    if running_only?
      return running_recommendation
    end

    capacity = capacity_score
    mode = derive_coaching_mode(capacity)
    compliance = compliance_tracker.compliance_ratio
    rest = check_rest_triggers(capacity, compliance)

    if rest
      return rest_result(rest[:type], rest[:reason], coaching_mode: mode, compliance_ratio: compliance)
    end

    session_json = build_training_session(capacity, mode)
    session_type = infer_session_type(session_json)
    rationale = build_session_rationale(session_json, mode, capacity)

    Result.new(
      session_type: session_type,
      session_json: session_json,
      coaching_mode: mode,
      rest_reason: nil,
      compliance_ratio: compliance,
      session_rationale: rationale
    )
  end

  def resolve(date)
    @plan.planned_sessions.find_or_create_by!(date: date) do |session|
      result = recommend
      session.session_type = result.session_type
      session.session_json = result.session_json
    end
  end

  def override_rest
    pool = exercise_pool
    pool = pool.reject { |ex| ExerciseCatalog.heavy_neural?(ex["name"]) }

    selected = select_exercises_from_pool(pool, capacity_score, "fatigue_management")

    selected.each do |ex|
      ex["sets"] = (ex["sets"].to_i * 0.6).ceil if ex["sets"]
      ex["rpe_target"] = [ex["rpe_target"].to_f, 7.0].min if ex["rpe_target"]
    end

    session_json = assemble_session(selected)

    Result.new(
      session_type: infer_session_type(session_json),
      session_json: session_json,
      coaching_mode: "fatigue_management",
      rest_reason: nil,
      compliance_ratio: compliance_tracker.compliance_ratio,
      session_rationale: "Reduced-volume session. You asked to override rest, so we've removed heavy compound movements and lowered the intensity."
    )
  end

  private

  # --- Coaching Mode ---

  def derive_coaching_mode(capacity)
    if capacity > 1.05
      "push"
    elsif capacity < 0.85
      "fatigue_management"
    else
      "maintain"
    end
  end

  # --- Rest Triggers ---

  def check_rest_triggers(capacity, compliance)
    readiness_trend = biometrics[:readiness_trend]

    # Trigger 1: Very low capacity + declining readiness
    if capacity < 0.75 && readiness_trend <= 0.95
      type = capacity < 0.70 ? "full_rest" : "active_recovery"
      return { type: type, reason: "Low capacity (#{(capacity * 100).round}%) with declining readiness" }
    end

    # Trigger 2: Rolling stress spike
    if rolling_stress_ratio > 1.25
      return { type: "active_recovery", reason: "Training stress 25%+ above baseline" }
    end

    # Trigger 3: All major muscle groups at or above weekly target
    if all_targets_met?
      return { type: "full_rest", reason: "All weekly muscle group targets met" }
    end

    # Trigger 4: Low compliance with abandoned sessions
    if compliance < 0.60 && recent_abandoned_count >= 2
      return { type: "mobility_session", reason: "Low compliance with #{recent_abandoned_count} abandoned sessions" }
    end

    nil
  end

  def rolling_stress_ratio
    AttuneddStrainCalculator.rolling_strain_ratio(user: @user)
  end

  def all_targets_met?
    breakdown = compliance_tracker.breakdown
    return false if breakdown.empty?

    major_groups = %w[chest back quads hamstrings glutes]
    major = breakdown.select { |b| major_groups.include?(b[:muscle]) }
    return false if major.empty?

    major.all? { |b| b[:ratio] >= 1.0 }
  end

  def recent_abandoned_count
    @user.workout_logs
      .abandoned
      .where(started_at: 7.days.ago..)
      .count
  end

  # --- Session Building ---

  def build_training_session(capacity, mode)
    pool = exercise_pool
    pool = pool.reject { |ex| ExerciseCatalog.heavy_neural?(ex["name"]) } if mode == "fatigue_management"

    selected = select_exercises_from_pool(pool, capacity, mode)

    # Apply volume adjustments
    selected.each do |ex|
      next unless ex["sets"]

      if mode == "fatigue_management"
        ex["sets"] = (ex["sets"].to_i * 0.7).ceil
        ex["rpe_target"] = [ex["rpe_target"].to_f, 7.0].min if ex["rpe_target"]
      elsif capacity < 0.85
        ex["sets"] = (ex["sets"].to_i * capacity).ceil
      end
    end

    assemble_session(selected)
  end

  def exercise_pool
    return @exercise_pool if defined?(@exercise_pool)

    seen = Set.new
    @exercise_pool = []

    @plan.plan_json.each do |template|
      next unless template.is_a?(Hash) && template["blocks"].is_a?(Array)

      template["blocks"].each do |block|
        next if %w[Warmup Cooldown].include?(block["name"])

        block["exercises"]&.each do |ex|
          next if ex["duration_minutes"] && !ex["sets"] # Skip cardio/warmup/cooldown
          next unless ex["name"] && ex["sets"]

          unless seen.include?(ex["name"])
            seen.add(ex["name"])
            @exercise_pool << ex.dup
          end
        end
      end
    end

    @exercise_pool
  end

  def select_exercises_from_pool(pool, capacity, mode)
    max_exercises = compute_max_exercises(mode)
    deficits = compute_muscle_deficits
    recently_trained = recently_trained_muscles

    # Tag exercises with catalog data
    tagged = pool.filter_map do |ex|
      entry = ExerciseCatalog.lookup(ex["name"])
      next unless entry
      { exercise: ex, entry: entry }
    end

    # Separate compounds from isolations
    compounds = tagged.select { |t| t[:entry].secondary_muscles.any? }
    isolations = tagged.select { |t| t[:entry].secondary_muscles.empty? }

    selected = []
    covered_muscles = Set.new

    # Pass 1: Compounds (up to 60% of max)
    compound_cap = (max_exercises * 0.6).ceil
    sorted_compounds = compounds.sort_by do |t|
      muscle = t[:entry].primary_muscle
      deficit = deficits[muscle] || 0
      target = targets[muscle] || 1
      -(deficit.to_f / target)
    end

    sorted_compounds.each do |t|
      break if selected.size >= compound_cap

      muscle = t[:entry].primary_muscle
      next if skip_muscle?(muscle, recently_trained, deficits)

      selected << t[:exercise].dup
      covered_muscles.add(muscle)
      t[:entry].secondary_muscles.each { |m| covered_muscles.add(m) }
    end

    # Pass 2: Isolations for uncovered deficit muscles
    sorted_isolations = isolations.sort_by do |t|
      muscle = t[:entry].primary_muscle
      deficit = deficits[muscle] || 0
      target = targets[muscle] || 1
      -(deficit.to_f / target)
    end

    sorted_isolations.each do |t|
      break if selected.size >= max_exercises

      muscle = t[:entry].primary_muscle
      next if skip_muscle?(muscle, recently_trained, deficits)

      selected << t[:exercise].dup
      covered_muscles.add(muscle)
    end

    selected
  end

  def skip_muscle?(muscle, recently_trained, deficits)
    target = targets[muscle] || 0
    deficit = deficits[muscle] || 0
    critical = target > 0 && deficit > (target * 0.5)

    recently_trained.include?(muscle) && !critical
  end

  def compute_max_exercises(mode)
    base = (@prefs&.session_minutes || 60) / 10
    case mode
    when "push"
      base + 1
    when "fatigue_management"
      (base * 0.7).ceil
    else
      base
    end
  end

  def compute_muscle_deficits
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

  def targets
    @targets ||= WeeklyTargets.for(
      training_type: @prefs&.training_type,
      primary_goal: @prefs&.primary_goal,
      overrides: @plan&.custom_weekly_targets
    )
  end

  # --- Session Rationale ---

  def build_session_rationale(session_json, mode, capacity)
    exercises = session_json.dig("blocks")&.flat_map { |b| b["exercises"] || [] } || []
    muscles = exercises.filter_map { |ex| ExerciseCatalog.lookup(ex["name"])&.primary_muscle }.uniq

    deficits = compute_muscle_deficits
    deficit_muscles = deficits.select { |_, v| v > 0 }.sort_by { |_, v| -v }.map(&:first)
    recently = recently_trained_muscles

    parts = []

    # Session type context
    session_type = infer_session_type(session_json)
    type_label = session_type.gsub("_", " ").capitalize
    parts << "#{type_label} today."

    # Deficit-driven reasoning
    targeted_deficits = (muscles & deficit_muscles).first(3)
    if targeted_deficits.any?
      names = targeted_deficits.map { |m| m.gsub("_", " ") }.join(" and ")
      parts << "Your #{names} #{targeted_deficits.size == 1 ? 'needs' : 'need'} volume this week."
    end

    # Recovery awareness
    if recently.any?
      rested = muscles.reject { |m| recently.include?(m) }
      if rested.any? && rested.size <= 3
        names = rested.first(2).map { |m| m.gsub("_", " ") }.join(" and ")
        parts << "#{names.capitalize} #{rested.size == 1 ? 'is' : 'are'} well-recovered."
      end
    end

    # Coaching mode context
    case mode
    when "push"
      parts << "You're well-recovered — push hard today."
    when "fatigue_management"
      parts << "Volume and intensity are reduced to manage fatigue."
    end

    parts.join(" ")
  end

  # --- Session Type Inference ---

  def infer_session_type(session_json)
    exercises = session_json.dig("blocks")&.flat_map { |b| b["exercises"] || [] } || []
    muscles = exercises.filter_map { |ex| ExerciseCatalog.lookup(ex["name"])&.primary_muscle }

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
    else
      "legs"
    end
  end

  # --- Assembly ---

  def assemble_session(exercises)
    {
      "session_type" => "training",
      "blocks" => [
        { "name" => "Warmup", "exercises" => [
          { "name" => "General Warmup", "duration_minutes" => 5, "notes" => "Light cardio + dynamic stretches" }
        ] },
        { "name" => "Main", "exercises" => exercises },
        { "name" => "Cooldown", "exercises" => [
          { "name" => "Stretching", "duration_minutes" => 5, "notes" => "Static stretches for worked muscles" }
        ] }
      ]
    }
  end

  # --- Running Plans ---

  def running_only?
    @prefs&.training_type == "running"
  end

  def running_recommendation
    resolver = SessionResolver.new(@plan)
    template = resolver.send(:template_for, Date.current)
    capacity = capacity_score
    mode = derive_coaching_mode(capacity)

    # Apply capacity adjustments for fatigue_management
    if mode == "fatigue_management" && template["blocks"]
      template = template.deep_dup
      template["blocks"].each do |block|
        block["exercises"]&.each do |ex|
          if ex["duration_minutes"]
            ex["duration_minutes"] = (ex["duration_minutes"].to_i * 0.7).ceil
          end
        end
      end
    end

    rationale = case template["session_type"]
    when "zone2_run" then "Easy run today. Aerobic base building at conversational pace."
    when "intervals" then "Interval session. High-intensity work to improve speed and VO2 max."
    when "tempo" then "Tempo run. Building your lactate threshold at comfortably hard pace."
    when "long_run" then "Long run today. Focus on time on feet at an easy, steady pace."
    else "Running session. Stay in the prescribed heart rate zones."
    end

    Result.new(
      session_type: template["session_type"],
      session_json: template,
      coaching_mode: mode,
      rest_reason: nil,
      compliance_ratio: 0.0,
      session_rationale: rationale
    )
  end

  # --- Helpers ---

  def capacity_score
    @capacity_score ||= CapacityCalculator.for_user(@user).capacity_score
  end

  def biometrics
    @biometrics ||= BiometricAggregator.new(@user).biometrics
  end

  def compliance_tracker
    @compliance_tracker ||= ComplianceTracker.new(@user)
  end

  def rest_result(type, reason, coaching_mode: "maintain", compliance_ratio: 0.0)
    rationale = case type
    when "full_rest" then "Rest day. #{reason}. Recovery is when your body adapts and gets stronger."
    when "active_recovery" then "Active recovery today. #{reason}. Light movement helps flush fatigue."
    when "mobility_session" then "Mobility session. #{reason}. Keeping you moving and injury-free."
    else "Rest day. #{reason}."
    end

    Result.new(
      session_type: type,
      session_json: REST_TEMPLATES[type] || REST_TEMPLATES["full_rest"],
      coaching_mode: coaching_mode,
      rest_reason: reason,
      compliance_ratio: compliance_ratio,
      session_rationale: rationale
    )
  end
end
