module WeeklyTargets
  # Volume targets (weekly sets per muscle group) by training_type × primary_goal.
  # Based on evidence-based hypertrophy research (Schoenfeld et al.) scaled by goal emphasis.
  TARGETS = {
    # Bodybuilding
    ["bodybuilding", "hypertrophy"] => { "chest" => 12, "back" => 14, "quads" => 12, "hamstrings" => 10, "glutes" => 8, "front_delts" => 8, "side_delts" => 10, "rear_delts" => 8, "biceps" => 10, "triceps" => 10, "calves" => 8 },
    ["bodybuilding", "strength"] => { "chest" => 10, "back" => 12, "quads" => 10, "hamstrings" => 8, "glutes" => 8, "front_delts" => 6, "side_delts" => 6, "rear_delts" => 6, "biceps" => 6, "triceps" => 6, "calves" => 6 },
    ["bodybuilding", "fat_loss"] => { "chest" => 10, "back" => 12, "quads" => 10, "hamstrings" => 8, "glutes" => 8, "front_delts" => 6, "side_delts" => 8, "rear_delts" => 6, "biceps" => 8, "triceps" => 8, "calves" => 6 },
    ["bodybuilding", "endurance"] => { "chest" => 8, "back" => 10, "quads" => 8, "hamstrings" => 6, "glutes" => 6, "front_delts" => 6, "side_delts" => 6, "rear_delts" => 6, "biceps" => 6, "triceps" => 6, "calves" => 6 },

    # Running — no muscle volume targets (cardio-only)
    ["running", "hypertrophy"] => {},
    ["running", "strength"] => {},
    ["running", "fat_loss"] => {},
    ["running", "endurance"] => {},

    # Hybrid — reduced targets (strength sessions fewer per week)
    ["hybrid", "hypertrophy"] => { "chest" => 8, "back" => 10, "quads" => 8, "hamstrings" => 6, "glutes" => 6, "front_delts" => 6, "side_delts" => 6, "rear_delts" => 6, "biceps" => 6, "triceps" => 6, "calves" => 4 },
    ["hybrid", "strength"] => { "chest" => 6, "back" => 8, "quads" => 8, "hamstrings" => 6, "glutes" => 6, "front_delts" => 4, "side_delts" => 4, "rear_delts" => 4, "biceps" => 4, "triceps" => 4, "calves" => 4 },
    ["hybrid", "fat_loss"] => { "chest" => 6, "back" => 8, "quads" => 6, "hamstrings" => 6, "glutes" => 6, "front_delts" => 4, "side_delts" => 6, "rear_delts" => 4, "biceps" => 6, "triceps" => 6, "calves" => 4 },
    ["hybrid", "endurance"] => { "chest" => 4, "back" => 6, "quads" => 4, "hamstrings" => 4, "glutes" => 4, "front_delts" => 4, "side_delts" => 4, "rear_delts" => 4, "biceps" => 4, "triceps" => 4, "calves" => 4 },
  }.freeze

  def self.for(training_type:, primary_goal:, overrides: nil)
    base = TARGETS[[training_type.to_s, primary_goal.to_s]] || {}
    return base unless overrides.is_a?(Hash)

    base.merge(overrides)
  end
end
