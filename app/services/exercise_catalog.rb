module ExerciseCatalog
  Entry = Data.define(:name, :primary_muscle, :secondary_muscles, :movement_pattern, :equipment_type, :neural_load)

  EXERCISES = [
    # --- Barbell Compounds ---
    Entry.new(name: "Barbell Back Squat", primary_muscle: "quads", secondary_muscles: %w[glutes hamstrings], movement_pattern: "squat", equipment_type: "barbell", neural_load: :high),
    Entry.new(name: "Barbell Bench Press", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "barbell", neural_load: :high),
    Entry.new(name: "Deadlift", primary_muscle: "back", secondary_muscles: %w[hamstrings glutes], movement_pattern: "hip_hinge", equipment_type: "barbell", neural_load: :high),
    Entry.new(name: "Front Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "barbell", neural_load: :high),
    Entry.new(name: "Overhead Press", primary_muscle: "front_delts", secondary_muscles: %w[triceps side_delts], movement_pattern: "vertical_push", equipment_type: "barbell", neural_load: :moderate),
    Entry.new(name: "Barbell Row", primary_muscle: "back", secondary_muscles: %w[biceps rear_delts], movement_pattern: "horizontal_pull", equipment_type: "barbell", neural_load: :moderate),
    Entry.new(name: "Romanian Deadlift", primary_muscle: "hamstrings", secondary_muscles: %w[glutes back], movement_pattern: "hip_hinge", equipment_type: "barbell", neural_load: :moderate),
    Entry.new(name: "Barbell Curls", primary_muscle: "biceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "barbell", neural_load: :low),
    Entry.new(name: "Hip Thrust", primary_muscle: "glutes", secondary_muscles: %w[hamstrings], movement_pattern: "hip_hinge", equipment_type: "barbell", neural_load: :moderate),

    # --- Dumbbell ---
    Entry.new(name: "Dumbbell Bench Press", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Incline Dumbbell Press", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Dumbbell Shoulder Press", primary_muscle: "front_delts", secondary_muscles: %w[triceps side_delts], movement_pattern: "vertical_push", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Dumbbell Lunges", primary_muscle: "quads", secondary_muscles: %w[glutes hamstrings], movement_pattern: "lunge", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Dumbbell Row", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "horizontal_pull", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Lateral Raise", primary_muscle: "side_delts", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "dumbbell", neural_load: :low),
    Entry.new(name: "Bicep Curls", primary_muscle: "biceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "dumbbell", neural_load: :low),
    Entry.new(name: "Hammer Curls", primary_muscle: "biceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "dumbbell", neural_load: :low),
    Entry.new(name: "Rear Delt Flyes", primary_muscle: "rear_delts", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "dumbbell", neural_load: :low),
    Entry.new(name: "Dumbbell Flyes", primary_muscle: "chest", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "dumbbell", neural_load: :low),
    Entry.new(name: "Walking Lunges", primary_muscle: "quads", secondary_muscles: %w[glutes hamstrings], movement_pattern: "lunge", equipment_type: "dumbbell", neural_load: :moderate),

    # --- Cable/Machine ---
    Entry.new(name: "Lat Pulldown", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "cable", neural_load: :moderate),
    Entry.new(name: "Seated Cable Row", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "horizontal_pull", equipment_type: "cable", neural_load: :moderate),
    Entry.new(name: "Face Pulls", primary_muscle: "rear_delts", secondary_muscles: %w[back], movement_pattern: "horizontal_pull", equipment_type: "cable", neural_load: :low),
    Entry.new(name: "Cable Flyes", primary_muscle: "chest", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "cable", neural_load: :low),
    Entry.new(name: "Tricep Pushdowns", primary_muscle: "triceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "cable", neural_load: :low),
    Entry.new(name: "Overhead Tricep Extension", primary_muscle: "triceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "cable", neural_load: :low),
    Entry.new(name: "Leg Press", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "machine", neural_load: :moderate),
    Entry.new(name: "Leg Curls", primary_muscle: "hamstrings", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "machine", neural_load: :low),
    Entry.new(name: "Leg Extension", primary_muscle: "quads", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "machine", neural_load: :low),
    Entry.new(name: "Calf Raises", primary_muscle: "calves", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "machine", neural_load: :low),

    # --- Bodyweight ---
    Entry.new(name: "Pull-ups", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Bulgarian Split Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "lunge", equipment_type: "dumbbell", neural_load: :moderate),

    # --- Home Equipment Swaps ---
    Entry.new(name: "Push-ups / Dumbbell Floor Press", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Goblet Squat / Bulgarian Split Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Dumbbell Romanian Deadlift", primary_muscle: "hamstrings", secondary_muscles: %w[glutes back], movement_pattern: "hip_hinge", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Goblet Squat / Step-ups", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Resistance Band Pulldown", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "band", neural_load: :low),
    Entry.new(name: "Dumbbell Row (Supported)", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "horizontal_pull", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Nordic Curl / Slider Curl", primary_muscle: "hamstrings", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Sissy Squat / Wall Sit", primary_muscle: "quads", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Diamond Push-ups / Band Pushdowns", primary_muscle: "triceps", secondary_muscles: %w[chest], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Band Pull-aparts", primary_muscle: "rear_delts", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "band", neural_load: :low),

    # --- Minimal Equipment Swaps ---
    Entry.new(name: "Push-ups", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Bodyweight Squat / Pistol Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Single-Leg Deadlift", primary_muscle: "hamstrings", secondary_muscles: %w[glutes], movement_pattern: "hip_hinge", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Pike Push-ups", primary_muscle: "front_delts", secondary_muscles: %w[triceps], movement_pattern: "vertical_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Inverted Row", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "horizontal_pull", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Jump Squats", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Pull-ups / Inverted Row", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Decline Push-ups", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Wide Push-ups", primary_muscle: "chest", secondary_muscles: %w[triceps], movement_pattern: "horizontal_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Nordic Curl", primary_muscle: "hamstrings", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Sissy Squat", primary_muscle: "quads", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Diamond Push-ups", primary_muscle: "triceps", secondary_muscles: %w[chest], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Bodyweight Skull Crushers", primary_muscle: "triceps", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Band Pull-aparts / YTW", primary_muscle: "rear_delts", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Band Lateral Raise", primary_muscle: "side_delts", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "band", neural_load: :low),
    Entry.new(name: "Chin-ups", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Neutral Grip Chin-ups", primary_muscle: "back", secondary_muscles: %w[biceps], movement_pattern: "vertical_pull", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Push-up Variations", primary_muscle: "chest", secondary_muscles: %w[triceps front_delts], movement_pattern: "horizontal_push", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Bodyweight Lunges", primary_muscle: "quads", secondary_muscles: %w[glutes hamstrings], movement_pattern: "lunge", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Goblet Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "squat", equipment_type: "dumbbell", neural_load: :moderate),
    Entry.new(name: "Glute Bridge", primary_muscle: "glutes", secondary_muscles: %w[hamstrings], movement_pattern: "hip_hinge", equipment_type: "bodyweight", neural_load: :low),
    Entry.new(name: "Bodyweight Bulgarian Split Squat", primary_muscle: "quads", secondary_muscles: %w[glutes], movement_pattern: "lunge", equipment_type: "bodyweight", neural_load: :moderate),
    Entry.new(name: "Single-Leg Calf Raise", primary_muscle: "calves", secondary_muscles: %w[], movement_pattern: "isolation", equipment_type: "bodyweight", neural_load: :low),
  ].freeze

  INDEX_BY_NAME = EXERCISES.each_with_object({}) { |e, h| h[e.name] = e }.freeze
  INDEX_BY_MUSCLE = EXERCISES.each_with_object(Hash.new { |h, k| h[k] = [] }) do |e, h|
    h[e.primary_muscle] << e
    e.secondary_muscles.each { |m| h[m] << e }
  end.transform_values(&:uniq).freeze

  HEAVY_NEURAL_NAMES = %w[
    Barbell\ Back\ Squat
    Deadlift
    Barbell\ Bench\ Press
    Front\ Squat
  ].to_set.freeze

  EQUIPMENT_COMPAT = {
    "barbell" => %w[barbell dumbbell],
    "dumbbell" => %w[dumbbell barbell bodyweight],
    "cable" => %w[cable band dumbbell],
    "machine" => %w[machine cable dumbbell bodyweight],
    "bodyweight" => %w[bodyweight band dumbbell],
    "band" => %w[band bodyweight]
  }.freeze

  def self.lookup(name)
    INDEX_BY_NAME[name]
  end

  def self.for_muscle(muscle)
    INDEX_BY_MUSCLE[muscle] || []
  end

  def self.compatible_swaps(name, equipment: nil)
    entry = lookup(name)
    return [] unless entry

    candidates = EXERCISES.select { |e| e.movement_pattern == entry.movement_pattern && e.name != name }

    if equipment
      compat = EQUIPMENT_COMPAT[equipment] || [equipment]
      candidates = candidates.select { |e| compat.include?(e.equipment_type) }
    end

    # Sort: same primary_muscle first, then by equipment match
    candidates.sort_by do |e|
      [
        e.primary_muscle == entry.primary_muscle ? 0 : 1,
        e.equipment_type == entry.equipment_type ? 0 : 1,
        e.name
      ]
    end
  end

  def self.heavy_neural?(name)
    HEAVY_NEURAL_NAMES.include?(name)
  end

  def self.lookup_for_user(name, user)
    lookup(name) ||
      EXERCISES.find { |e| e.name.downcase == name.downcase } ||
      user&.custom_exercises&.find_by("LOWER(name) = ?", name.downcase)&.to_catalog_entry
  end

  def self.all_for_user(user)
    all = EXERCISES.dup
    all += user.custom_exercises.map(&:to_catalog_entry) if user
    all
  end
end
