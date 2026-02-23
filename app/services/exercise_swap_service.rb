class ExerciseSwapService
  # Map user equipment setting to catalog equipment filter
  # "gym" has all equipment, so no filter needed
  EQUIPMENT_MAP = {
    "home" => "dumbbell",
    "minimal" => "bodyweight"
  }.freeze

  def initialize(user)
    @user = user
    @equipment = EQUIPMENT_MAP[user.workout_preference&.equipment]
  end

  def swaps_for(exercise_name)
    entry = ExerciseCatalog.lookup(exercise_name)
    return [] unless entry

    candidates = ExerciseCatalog.compatible_swaps(exercise_name, equipment: @equipment)

    # Sort: same primary_muscle first, then equipment match, then alphabetical
    candidates.sort_by do |e|
      [
        e.primary_muscle == entry.primary_muscle ? 0 : 1,
        e.equipment_type == entry.equipment_type ? 0 : 1,
        e.name
      ]
    end
  end
end
