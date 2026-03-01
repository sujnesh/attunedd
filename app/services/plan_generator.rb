class PlanGenerator
  def initialize(user)
    @user = user
    @prefs = user.workout_preference
    @age = user.age
    @weight_kg = user.weight_kg
  end

  def generate!
    # Deactivate any existing plans
    @user.plans.update_all(active: false)

    plan = @user.plans.create!(
      name: plan_name,
      training_type: @prefs.training_type,
      starts_on: Date.current.beginning_of_week(:monday),
      plan_json: build_week_template,
      active: true
    )

    plan
  end

  private

  def plan_name
    case @prefs.training_type
    when "bodybuilding"
      bodybuilding_plan_name
    when "running"
      "Running #{@prefs.days_per_week}-Day"
    when "hybrid"
      "Hybrid #{@prefs.days_per_week}-Day"
    end
  end

  def bodybuilding_plan_name
    case @prefs.days_per_week
    when 3
      "Full Body 3-Day"
    when 4
      "Upper/Lower 4-Day"
    when 5
      "Push/Pull/Legs 5-Day"
    when 6
      "Push/Pull/Legs 6-Day"
    end
  end

  def build_week_template
    case @prefs.training_type
    when "bodybuilding"
      bodybuilding_template
    when "running"
      running_template
    when "hybrid"
      hybrid_template
    end
  end

  # --- Bodybuilding Templates ---

  def bodybuilding_template
    case @prefs.days_per_week
    when 3 then full_body_3day
    when 4 then upper_lower_4day
    when 5 then ppl_5day
    when 6 then ppl_6day
    end
  end

  def full_body_3day
    week = rest_week
    week[0] = full_body_session("A", focus: "squat")
    week[2] = full_body_session("B", focus: "bench")
    week[4] = full_body_session("C", focus: "deadlift")
    week
  end

  def upper_lower_4day
    week = rest_week
    week[0] = upper_session("Upper A", focus: "push")
    week[1] = lower_session("Lower A", focus: "squat")
    week[3] = upper_session("Upper B", focus: "pull")
    week[4] = lower_session("Lower B", focus: "deadlift")
    week
  end

  def ppl_5day
    week = rest_week
    week[0] = push_session("Push")
    week[1] = pull_session("Pull")
    week[2] = legs_session("Legs")
    week[4] = upper_session("Upper", focus: "push")
    week[5] = lower_session("Lower", focus: "squat")
    week
  end

  def ppl_6day
    week = rest_week
    week[0] = push_session("Push A")
    week[1] = pull_session("Pull A")
    week[2] = legs_session("Legs A")
    week[3] = push_session("Push B")
    week[4] = pull_session("Pull B")
    week[5] = legs_session("Legs B")
    week
  end

  # --- Running Templates ---

  def running_template
    case @prefs.days_per_week
    when 3 then running_3day
    when 4 then running_4day
    when 5 then running_5day
    when 6 then running_6day
    end
  end

  def running_3day
    week = rest_week
    week[0] = zone2_run("Easy Run", minutes: 35)
    week[2] = interval_run("Intervals")
    week[5] = long_run("Long Run", minutes: 60)
    week
  end

  def running_4day
    week = rest_week
    week[0] = zone2_run("Easy Run", minutes: 35)
    week[2] = interval_run("Intervals")
    week[4] = zone2_run("Easy Run", minutes: 30)
    week[5] = long_run("Long Run", minutes: 70)
    week
  end

  def running_5day
    week = rest_week
    week[0] = zone2_run("Easy Run", minutes: 35)
    week[1] = zone2_run("Recovery Run", minutes: 25)
    week[2] = interval_run("Intervals")
    week[4] = zone2_run("Easy Run", minutes: 30)
    week[5] = long_run("Long Run", minutes: 75)
    week
  end

  def running_6day
    week = rest_week
    week[0] = zone2_run("Easy Run", minutes: 35)
    week[1] = zone2_run("Recovery Run", minutes: 25)
    week[2] = interval_run("Intervals")
    week[3] = zone2_run("Easy Run", minutes: 30)
    week[4] = tempo_run("Tempo Run")
    week[5] = long_run("Long Run", minutes: 80)
    week
  end

  # --- Hybrid Templates ---

  def hybrid_template
    case @prefs.days_per_week
    when 3 then hybrid_3day
    when 4 then hybrid_4day
    when 5 then hybrid_5day
    when 6 then hybrid_6day
    end
  end

  def hybrid_3day
    week = rest_week
    week[0] = full_body_session("Strength", focus: "squat")
    week[2] = interval_run("Intervals")
    week[4] = full_body_session("Strength", focus: "bench")
    week
  end

  def hybrid_4day
    week = rest_week
    week[0] = upper_session("Upper", focus: "push")
    week[1] = zone2_run("Easy Run", minutes: 30)
    week[3] = lower_session("Lower", focus: "squat")
    week[5] = long_run("Long Run", minutes: 60)
    week
  end

  def hybrid_5day
    week = rest_week
    week[0] = push_session("Push")
    week[1] = zone2_run("Easy Run", minutes: 35)
    week[2] = pull_session("Pull")
    week[4] = legs_session("Legs")
    week[5] = long_run("Long Run", minutes: 60)
    week
  end

  def hybrid_6day
    week = rest_week
    week[0] = upper_session("Upper", focus: "push")
    week[1] = zone2_run("Easy Run", minutes: 35)
    week[2] = lower_session("Lower", focus: "squat")
    week[3] = interval_run("Intervals")
    week[4] = upper_session("Upper", focus: "pull")
    week[5] = long_run("Long Run", minutes: 70)
    week
  end

  # --- Session Builders ---

  def rest_week
    Array.new(7) { rest_session }
  end

  def rest_session
    { "session_type" => "rest", "blocks" => [] }
  end

  def full_body_session(name, focus:)
    exercises = case focus
    when "squat"
      [
        exercise("Barbell Back Squat", 4, "6-8", 7, 180),
        exercise("Dumbbell Bench Press", 3, "8-10", 7, 120),
        exercise("Barbell Row", 3, "8-10", 7, 120),
        exercise("Overhead Press", 3, "8-12", 6, 90),
        exercise("Romanian Deadlift", 3, "10-12", 6, 90),
        exercise("Lateral Raise", 3, "12-15", 6, 60)
      ]
    when "bench"
      [
        exercise("Barbell Bench Press", 4, "6-8", 7, 180),
        exercise("Front Squat", 3, "8-10", 7, 120),
        exercise("Pull-ups", 3, "6-10", 7, 120),
        exercise("Dumbbell Lunges", 3, "10-12", 6, 90),
        exercise("Face Pulls", 3, "12-15", 6, 60),
        exercise("Bicep Curls", 3, "10-12", 6, 60)
      ]
    when "deadlift"
      [
        exercise("Deadlift", 4, "5-6", 8, 180),
        exercise("Incline Dumbbell Press", 3, "8-10", 7, 120),
        exercise("Seated Cable Row", 3, "10-12", 6, 90),
        exercise("Leg Press", 3, "10-12", 6, 120),
        exercise("Dumbbell Shoulder Press", 3, "8-12", 6, 90),
        exercise("Tricep Pushdowns", 3, "12-15", 6, 60)
      ]
    end

    adapt_for_equipment(build_session(name, "full_body", exercises))
  end

  def upper_session(name, focus:)
    exercises = case focus
    when "push"
      [
        exercise("Barbell Bench Press", 4, "6-8", 8, 180),
        exercise("Overhead Press", 3, "8-10", 7, 120),
        exercise("Barbell Row", 3, "8-10", 7, 120),
        exercise("Incline Dumbbell Press", 3, "10-12", 6, 90),
        exercise("Lat Pulldown", 3, "10-12", 6, 90),
        exercise("Lateral Raise", 3, "12-15", 6, 60),
        exercise("Tricep Pushdowns", 3, "12-15", 6, 60)
      ]
    when "pull"
      [
        exercise("Pull-ups", 4, "6-10", 8, 120),
        exercise("Barbell Row", 4, "6-8", 8, 180),
        exercise("Dumbbell Bench Press", 3, "8-10", 7, 120),
        exercise("Face Pulls", 3, "12-15", 6, 60),
        exercise("Dumbbell Shoulder Press", 3, "8-12", 6, 90),
        exercise("Bicep Curls", 3, "10-12", 6, 60),
        exercise("Rear Delt Flyes", 3, "12-15", 6, 60)
      ]
    end

    adapt_for_equipment(build_session(name, "upper", exercises))
  end

  def lower_session(name, focus:)
    exercises = case focus
    when "squat"
      [
        exercise("Barbell Back Squat", 4, "6-8", 8, 180),
        exercise("Romanian Deadlift", 3, "8-10", 7, 120),
        exercise("Leg Press", 3, "10-12", 7, 120),
        exercise("Walking Lunges", 3, "10-12 each", 6, 90),
        exercise("Leg Curls", 3, "10-12", 6, 60),
        exercise("Calf Raises", 4, "12-15", 6, 60)
      ]
    when "deadlift"
      [
        exercise("Deadlift", 4, "5-6", 8, 180),
        exercise("Front Squat", 3, "8-10", 7, 120),
        exercise("Hip Thrust", 3, "10-12", 7, 120),
        exercise("Bulgarian Split Squat", 3, "8-10 each", 7, 90),
        exercise("Leg Extension", 3, "12-15", 6, 60),
        exercise("Calf Raises", 4, "12-15", 6, 60)
      ]
    end

    adapt_for_equipment(build_session(name, "lower", exercises))
  end

  def push_session(name)
    exercises = [
      exercise("Barbell Bench Press", 4, "6-8", 8, 180),
      exercise("Overhead Press", 3, "8-10", 7, 120),
      exercise("Incline Dumbbell Press", 3, "10-12", 7, 90),
      exercise("Cable Flyes", 3, "12-15", 6, 60),
      exercise("Lateral Raise", 4, "12-15", 6, 60),
      exercise("Tricep Pushdowns", 3, "12-15", 6, 60),
      exercise("Overhead Tricep Extension", 3, "10-12", 6, 60)
    ]

    adapt_for_equipment(build_session(name, "push", exercises))
  end

  def pull_session(name)
    exercises = [
      exercise("Pull-ups", 4, "6-10", 8, 120),
      exercise("Barbell Row", 4, "6-8", 8, 180),
      exercise("Seated Cable Row", 3, "10-12", 7, 90),
      exercise("Face Pulls", 3, "12-15", 6, 60),
      exercise("Barbell Curls", 3, "8-10", 6, 60),
      exercise("Hammer Curls", 3, "10-12", 6, 60),
      exercise("Rear Delt Flyes", 3, "12-15", 6, 60)
    ]

    adapt_for_equipment(build_session(name, "pull", exercises))
  end

  def legs_session(name)
    exercises = [
      exercise("Barbell Back Squat", 4, "6-8", 8, 180),
      exercise("Romanian Deadlift", 3, "8-10", 7, 120),
      exercise("Leg Press", 3, "10-12", 7, 120),
      exercise("Walking Lunges", 3, "10-12 each", 6, 90),
      exercise("Leg Curls", 3, "10-12", 6, 60),
      exercise("Leg Extension", 3, "12-15", 6, 60),
      exercise("Calf Raises", 4, "12-15", 6, 60)
    ]

    adapt_for_equipment(build_session(name, "legs", exercises))
  end

  # --- Running Session Builders ---

  def zone2_run(name, minutes:)
    {
      "session_type" => "zone2_run",
      "blocks" => [
        { "name" => "Warmup", "exercises" => [
          { "name" => "Walk/Easy Jog", "duration_minutes" => 5, "notes" => "Gradually increase pace" }
        ] },
        { "name" => "Main", "exercises" => [
          { "name" => name, "duration_minutes" => minutes - 10, "zone" => "Zone 2",
            "notes" => "Conversational pace, HR 60-70% max" }
        ] },
        { "name" => "Cooldown", "exercises" => [
          { "name" => "Walk", "duration_minutes" => 5, "notes" => "Easy walk to bring HR down" }
        ] }
      ]
    }
  end

  def interval_run(name)
    {
      "session_type" => "intervals",
      "blocks" => [
        { "name" => "Warmup", "exercises" => [
          { "name" => "Easy Jog", "duration_minutes" => 10, "notes" => "Gradual warmup" }
        ] },
        { "name" => "Main", "exercises" => [
          { "name" => name, "intervals" => "6x400m", "rest_seconds" => 90,
            "zone" => "Zone 4-5", "notes" => "Hard effort, 90s walk/jog recovery between reps" }
        ] },
        { "name" => "Cooldown", "exercises" => [
          { "name" => "Easy Jog", "duration_minutes" => 10, "notes" => "Cool down gradually" }
        ] }
      ]
    }
  end

  def tempo_run(name)
    {
      "session_type" => "tempo",
      "blocks" => [
        { "name" => "Warmup", "exercises" => [
          { "name" => "Easy Jog", "duration_minutes" => 10, "notes" => "Gradual warmup" }
        ] },
        { "name" => "Main", "exercises" => [
          { "name" => name, "duration_minutes" => 20, "zone" => "Zone 3",
            "notes" => "Comfortably hard, can speak in short phrases" }
        ] },
        { "name" => "Cooldown", "exercises" => [
          { "name" => "Easy Jog", "duration_minutes" => 10, "notes" => "Cool down gradually" }
        ] }
      ]
    }
  end

  def long_run(name, minutes:)
    {
      "session_type" => "long_run",
      "blocks" => [
        { "name" => "Warmup", "exercises" => [
          { "name" => "Walk/Easy Jog", "duration_minutes" => 5, "notes" => "Gradual start" }
        ] },
        { "name" => "Main", "exercises" => [
          { "name" => name, "duration_minutes" => minutes - 10, "zone" => "Zone 2",
            "notes" => "Steady easy pace, focus on time on feet" }
        ] },
        { "name" => "Cooldown", "exercises" => [
          { "name" => "Walk", "duration_minutes" => 5, "notes" => "Easy walk to recover" }
        ] }
      ]
    }
  end

  # --- Helpers ---

  def exercise(name, sets, rep_range, rpe_target, rest_seconds, notes: nil)
    # Age-based adjustments
    adjusted_sets = sets
    adjusted_rpe = rpe_target
    adjusted_rest = rest_seconds
    adjusted_notes = notes

    if @age.present?
      if @age > 50
        # Lower volume, longer rest, capped RPE
        adjusted_sets = [sets - 1, 2].max
        adjusted_rpe = [rpe_target, 7].min
        adjusted_rest = (rest_seconds * 1.5).to_i
        adjusted_notes = [adjusted_notes, "Extended rest for recovery"].compact.join(". ")
      elsif @age < 20
        # Conservative loading, emphasis on form, capped RPE
        adjusted_rpe = [rpe_target, 7].min
        adjusted_notes = [adjusted_notes, "Focus on form"].compact.join(". ")
      end
    end

    entry = {
      "name" => name,
      "sets" => adjusted_sets,
      "rep_range" => rep_range,
      "rpe_target" => adjusted_rpe,
      "rest_seconds" => adjusted_rest,
      "notes" => adjusted_notes
    }

    # Add weight suggestion from current_lifts if available
    suggestion = starting_weight_note(name)
    entry["notes"] = [entry["notes"], suggestion].compact.join(". ") if suggestion

    entry
  end

  def build_session(name, session_type, exercises)
    {
      "session_type" => session_type,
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

  EQUIPMENT_SWAPS = {
    "home" => {
      "Barbell Bench Press" => "Push-ups / Dumbbell Floor Press",
      "Barbell Back Squat" => "Goblet Squat / Bulgarian Split Squat",
      "Deadlift" => "Dumbbell Romanian Deadlift",
      "Overhead Press" => "Dumbbell Shoulder Press",
      "Barbell Row" => "Dumbbell Row",
      "Leg Press" => "Goblet Squat / Step-ups",
      "Lat Pulldown" => "Resistance Band Pulldown",
      "Cable Flyes" => "Dumbbell Flyes",
      "Seated Cable Row" => "Dumbbell Row (Supported)",
      "Leg Curls" => "Nordic Curl / Slider Curl",
      "Leg Extension" => "Sissy Squat / Wall Sit",
      "Tricep Pushdowns" => "Diamond Push-ups / Band Pushdowns",
      "Face Pulls" => "Band Pull-aparts"
    },
    "minimal" => {
      "Barbell Bench Press" => "Push-ups",
      "Barbell Back Squat" => "Bodyweight Squat / Pistol Squat",
      "Deadlift" => "Single-Leg Deadlift",
      "Overhead Press" => "Pike Push-ups",
      "Barbell Row" => "Inverted Row",
      "Leg Press" => "Jump Squats",
      "Lat Pulldown" => "Pull-ups / Inverted Row",
      "Incline Dumbbell Press" => "Decline Push-ups",
      "Cable Flyes" => "Wide Push-ups",
      "Seated Cable Row" => "Inverted Row",
      "Leg Curls" => "Nordic Curl",
      "Leg Extension" => "Sissy Squat",
      "Tricep Pushdowns" => "Diamond Push-ups",
      "Overhead Tricep Extension" => "Bodyweight Skull Crushers",
      "Face Pulls" => "Band Pull-aparts / YTW",
      "Lateral Raise" => "Band Lateral Raise",
      "Bicep Curls" => "Chin-ups",
      "Barbell Curls" => "Chin-ups",
      "Hammer Curls" => "Neutral Grip Chin-ups",
      "Dumbbell Bench Press" => "Push-up Variations",
      "Dumbbell Shoulder Press" => "Pike Push-ups",
      "Dumbbell Lunges" => "Bodyweight Lunges",
      "Romanian Deadlift" => "Single-Leg Deadlift",
      "Front Squat" => "Goblet Squat",
      "Hip Thrust" => "Glute Bridge",
      "Bulgarian Split Squat" => "Bodyweight Bulgarian Split Squat",
      "Walking Lunges" => "Bodyweight Lunges",
      "Rear Delt Flyes" => "Band Pull-aparts",
      "Calf Raises" => "Single-Leg Calf Raise"
    }
  }.freeze

  def adapt_for_equipment(session)
    swaps = EQUIPMENT_SWAPS[@prefs.equipment]
    return session unless swaps

    session["blocks"].each do |block|
      block["exercises"].each do |ex|
        if swaps[ex["name"]]
          ex["name"] = swaps[ex["name"]]
        end
      end
    end

    session
  end

  # Map exercise names to current_lifts keys
  LIFT_KEY_MAP = {
    "Barbell Bench Press" => "bench",
    "Dumbbell Bench Press" => "bench",
    "Incline Dumbbell Press" => "bench",
    "Barbell Back Squat" => "squat",
    "Front Squat" => "squat",
    "Deadlift" => "deadlift",
    "Romanian Deadlift" => "deadlift"
  }.freeze

  # Working weight as percentage of 1RM by rep range
  WORKING_PCT = {
    "5-6" => 0.80,
    "6-8" => 0.75,
    "8-10" => 0.70,
    "10-12" => 0.65
  }.freeze

  def starting_weight_note(name)
    return nil if @prefs.experience_level == "beginner"

    lifts = @prefs.current_lifts
    return nil if lifts.blank?

    lift_key = LIFT_KEY_MAP[name]
    return nil unless lift_key

    max_value = lifts[lift_key]
    return nil unless max_value.is_a?(Numeric) && max_value.positive?

    unit = lifts["unit"] || "kg"
    pct = WORKING_PCT.values.first # default ~75%
    suggested = (max_value * pct).round

    # Use reduced percentage for derivative movements
    if name.include?("Romanian") || name.include?("Front") || name.include?("Incline") || name.include?("Dumbbell")
      suggested = (max_value * 0.55).round
    end

    "Start around #{suggested}#{unit}"
  end
end
