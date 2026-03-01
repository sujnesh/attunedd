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

  def self.description(name)
    DESCRIPTIONS[name]
  end

  def self.coaching_tip(name)
    COACHING_TIPS[name]
  end

  DESCRIPTIONS = {
    "Barbell Back Squat" => "Compound leg movement. Primary driver of quad, glute, and overall lower body strength.",
    "Barbell Bench Press" => "Compound pressing movement. Primary driver of chest, shoulder, and tricep development.",
    "Deadlift" => "Full-body pull from the floor. Builds posterior chain strength and overall power.",
    "Front Squat" => "Quad-dominant squat variation. Requires more upright posture than back squat.",
    "Overhead Press" => "Standing shoulder press. Builds overhead pressing strength and shoulder stability.",
    "Barbell Row" => "Horizontal pulling movement. Builds back thickness and bicep strength.",
    "Romanian Deadlift" => "Hip hinge focusing on hamstrings and glutes. Builds posterior chain without floor deadlift fatigue.",
    "Barbell Curls" => "Isolation for biceps. Allows heavier loading than dumbbell variations.",
    "Hip Thrust" => "Glute-dominant hip extension. Best isolation movement for glute development.",
    "Dumbbell Bench Press" => "Unilateral pressing for chest. Greater range of motion than barbell.",
    "Incline Dumbbell Press" => "Targets upper chest. Angle shifts emphasis to clavicular head of pectorals.",
    "Dumbbell Shoulder Press" => "Overhead press with dumbbells. More shoulder-friendly than barbell for some people.",
    "Dumbbell Lunges" => "Single-leg movement for quads and glutes. Builds stability and balance.",
    "Dumbbell Row" => "Unilateral back builder. Allows full range of motion and core stability work.",
    "Lateral Raise" => "Isolation for side delts. Key movement for shoulder width and cap development.",
    "Bicep Curls" => "Isolation for bicep peak. Control the tempo on the way down.",
    "Hammer Curls" => "Targets brachialis and forearms alongside biceps. Neutral grip variation.",
    "Rear Delt Flyes" => "Isolation for rear delts. Helps balance shoulder development and posture.",
    "Dumbbell Flyes" => "Chest isolation with stretch emphasis. Targets the chest through a large range of motion.",
    "Walking Lunges" => "Dynamic single-leg movement. Builds quad and glute strength with stability demands.",
    "Lat Pulldown" => "Vertical pulling for lats. Machine-based alternative to pull-ups.",
    "Seated Cable Row" => "Horizontal cable pull for back thickness. Constant tension throughout the movement.",
    "Face Pulls" => "Rear delt and rotator cuff exercise. Essential for shoulder health and posture.",
    "Cable Flyes" => "Chest isolation with constant cable tension. Good for finishing chest workouts.",
    "Tricep Pushdowns" => "Isolation for triceps. Cable provides constant tension through the range of motion.",
    "Overhead Tricep Extension" => "Targets the long head of triceps. Stretch position under load.",
    "Leg Press" => "Machine-based quad and glute builder. Allows heavy loading with lower back support.",
    "Leg Curls" => "Isolation for hamstrings. Machine provides consistent resistance curve.",
    "Leg Extension" => "Quad isolation. Good for targeting quads without lower back involvement.",
    "Calf Raises" => "Isolation for calves. High reps with full range of motion are key.",
    "Pull-ups" => "Bodyweight vertical pull. Gold standard for lat development and upper body strength.",
    "Bulgarian Split Squat" => "Elevated single-leg squat. Excellent for quad and glute development with less spinal load."
  }.freeze

  COACHING_TIPS = {
    "Barbell Back Squat" => "Brace your core. Drive through your heels. Aim for parallel or below.",
    "Barbell Bench Press" => "Keep shoulder blades pinched. Drive through your heels. Control the descent.",
    "Deadlift" => "Brace your core. Hinge at the hips, not the lower back. Keep the bar close.",
    "Front Squat" => "Elbows high. Stay upright. If wrists hurt, try cross-grip.",
    "Overhead Press" => "Squeeze glutes at the top. Don't lean back excessively.",
    "Barbell Row" => "Pull to your lower chest. Don't use too much body English.",
    "Romanian Deadlift" => "Push hips back, not down. Feel the stretch in your hamstrings.",
    "Barbell Curls" => "Don't swing the weight. Control the negative.",
    "Hip Thrust" => "Squeeze glutes hard at the top. Pause for 1 second.",
    "Dumbbell Bench Press" => "Touch dumbbells to outer chest. Press up and slightly inward.",
    "Incline Dumbbell Press" => "30-45 degree incline. Don't go too steep or it becomes a shoulder press.",
    "Dumbbell Shoulder Press" => "Start at ear level. Full lockout at the top.",
    "Dumbbell Lunges" => "Long step for glutes, short step for quads. Keep torso upright.",
    "Dumbbell Row" => "Pull elbow past your body. Squeeze your back at the top.",
    "Lateral Raise" => "Slight bend in elbows. Lead with pinkies for better side delt activation.",
    "Bicep Curls" => "Don't swing the weight. Squeeze at the top, slow on the way down.",
    "Hammer Curls" => "Keep elbows pinned to your sides. Control the movement.",
    "Rear Delt Flyes" => "Light weight, high reps. Focus on squeezing the rear delts.",
    "Dumbbell Flyes" => "Slight elbow bend. Stop when you feel a stretch, don't overextend.",
    "Walking Lunges" => "Control each step. Push through the front heel to stand up.",
    "Lat Pulldown" => "Pull to your upper chest. Lean back slightly. Squeeze your lats.",
    "Seated Cable Row" => "Pull to your belly button. Keep your back straight.",
    "Face Pulls" => "Pull to your forehead. Externally rotate at the end of each rep.",
    "Cable Flyes" => "Step forward for a stretch. Bring hands together with a slight arc.",
    "Tricep Pushdowns" => "Lock elbows at your sides. Full extension at the bottom.",
    "Overhead Tricep Extension" => "Keep elbows close to your head. Full stretch at the bottom.",
    "Leg Press" => "Don't lock out knees. Lower until thighs are parallel to the platform.",
    "Leg Curls" => "Full range of motion. Squeeze hamstrings at the contracted position.",
    "Leg Extension" => "Full lockout at the top. Slow on the way down.",
    "Calf Raises" => "Full stretch at the bottom, hard squeeze at the top. Pause at both ends.",
    "Pull-ups" => "Full dead hang at the bottom. Chin over the bar at the top.",
    "Bulgarian Split Squat" => "Most of your weight on the front foot. Back foot is just for balance."
  }.freeze
end
