module WorkoutParser
  class ExerciseMatcher
    ALIASES = {
      # Barbell compounds
      "bench" => "Barbell Bench Press",
      "bench press" => "Barbell Bench Press",
      "bb bench" => "Barbell Bench Press",
      "flat bench" => "Barbell Bench Press",
      "squat" => "Barbell Back Squat",
      "squats" => "Barbell Back Squat",
      "back squat" => "Barbell Back Squat",
      "bb squat" => "Barbell Back Squat",
      "dl" => "Deadlift",
      "deadlift" => "Deadlift",
      "deadlifts" => "Deadlift",
      "front squat" => "Front Squat",
      "front squats" => "Front Squat",
      "ohp" => "Overhead Press",
      "overhead press" => "Overhead Press",
      "press" => "Overhead Press",
      "military press" => "Overhead Press",
      "barbell row" => "Barbell Row",
      "bb row" => "Barbell Row",
      "bent over row" => "Barbell Row",
      "rows" => "Barbell Row",
      "rdl" => "Romanian Deadlift",
      "romanian deadlift" => "Romanian Deadlift",
      "romanian dl" => "Romanian Deadlift",
      "bb curls" => "Barbell Curls",
      "barbell curls" => "Barbell Curls",
      "hip thrust" => "Hip Thrust",
      "hip thrusts" => "Hip Thrust",

      # Dumbbell
      "db bench" => "Dumbbell Bench Press",
      "db bench press" => "Dumbbell Bench Press",
      "dumbbell bench" => "Dumbbell Bench Press",
      "incline db press" => "Incline Dumbbell Press",
      "incline press" => "Incline Dumbbell Press",
      "incline bench" => "Incline Dumbbell Press",
      "incline dumbbell" => "Incline Dumbbell Press",
      "db shoulder press" => "Dumbbell Shoulder Press",
      "db ohp" => "Dumbbell Shoulder Press",
      "lunges" => "Dumbbell Lunges",
      "db lunges" => "Dumbbell Lunges",
      "db row" => "Dumbbell Row",
      "dumbbell row" => "Dumbbell Row",
      "lat raise" => "Lateral Raise",
      "lateral raise" => "Lateral Raise",
      "lateral raises" => "Lateral Raise",
      "side raise" => "Lateral Raise",
      "curls" => "Bicep Curls",
      "bicep curls" => "Bicep Curls",
      "bicep curl" => "Bicep Curls",
      "hammer curls" => "Hammer Curls",
      "hammer curl" => "Hammer Curls",
      "rear delt flyes" => "Rear Delt Flyes",
      "rear delts" => "Rear Delt Flyes",
      "db flyes" => "Dumbbell Flyes",
      "flyes" => "Dumbbell Flyes",
      "walking lunges" => "Walking Lunges",

      # Cable/Machine
      "pulldown" => "Lat Pulldown",
      "lat pulldown" => "Lat Pulldown",
      "lat pulldowns" => "Lat Pulldown",
      "cable row" => "Seated Cable Row",
      "seated row" => "Seated Cable Row",
      "face pulls" => "Face Pulls",
      "face pull" => "Face Pulls",
      "cable flyes" => "Cable Flyes",
      "cable fly" => "Cable Flyes",
      "pushdowns" => "Tricep Pushdowns",
      "tricep pushdowns" => "Tricep Pushdowns",
      "tricep pushdown" => "Tricep Pushdowns",
      "overhead extension" => "Overhead Tricep Extension",
      "tricep extension" => "Overhead Tricep Extension",
      "leg press" => "Leg Press",
      "leg curls" => "Leg Curls",
      "leg curl" => "Leg Curls",
      "hamstring curl" => "Leg Curls",
      "hamstring curls" => "Leg Curls",
      "leg extension" => "Leg Extension",
      "leg extensions" => "Leg Extension",
      "calf raises" => "Calf Raises",
      "calf raise" => "Calf Raises",
      "calves" => "Calf Raises",

      # Bodyweight
      "pullups" => "Pull-ups",
      "pull ups" => "Pull-ups",
      "pull-ups" => "Pull-ups",
      "chinups" => "Chin-ups",
      "chin ups" => "Chin-ups",
      "chin-ups" => "Chin-ups",
      "bss" => "Bulgarian Split Squat",
      "bulgarian split squat" => "Bulgarian Split Squat",
      "bulgarian" => "Bulgarian Split Squat",
      "push ups" => "Push-ups",
      "push-ups" => "Push-ups",
      "pushups" => "Push-ups",
      "dips" => "Diamond Push-ups",
      "goblet squat" => "Goblet Squat",
      "goblet squats" => "Goblet Squat",
      "glute bridge" => "Glute Bridge",
      "glute bridges" => "Glute Bridge",
    }.freeze

    ALIAS_INDEX = ALIASES.transform_keys(&:downcase).freeze

    MIN_SUBSTRING_LENGTH = 4

    def initialize(user: nil)
      @user = user
    end

    def match(raw_exercise)
      return [nil, 0.0] if raw_exercise.blank?

      name = raw_exercise.strip

      # 1. Exact catalog match
      if ExerciseCatalog.lookup(name)
        return [name, 1.0]
      end

      # 2. Case-insensitive catalog match
      entry = ExerciseCatalog::EXERCISES.find { |e| e.name.downcase == name.downcase }
      if entry
        return [entry.name, 1.0]
      end

      # 3. Alias map
      downcased = name.downcase
      if (canonical = ALIAS_INDEX[downcased])
        return [canonical, 0.95]
      end

      # 4. Substring match (>=4 chars, unique match only)
      if downcased.length >= MIN_SUBSTRING_LENGTH
        matches = ExerciseCatalog::EXERCISES.select { |e| e.name.downcase.include?(downcased) }
        if matches.length == 1
          return [matches.first.name, 0.85]
        end
      end

      # 5. User custom exercises (DB lookup)
      if @user
        custom = @user.custom_exercises.find_by("LOWER(name) = ?", downcased)
        if custom
          return [custom.name, 1.0]
        end
      end

      # 6. No match
      [nil, 0.0]
    end
  end
end
