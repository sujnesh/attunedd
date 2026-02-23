class CustomExercise < ApplicationRecord
  belongs_to :user

  VALID_MUSCLES = %w[back biceps calves chest front_delts glutes hamstrings quads rear_delts side_delts triceps].freeze
  VALID_MOVEMENTS = %w[hip_hinge horizontal_pull horizontal_push isolation lunge squat vertical_pull vertical_push].freeze

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }
  validates :primary_muscle, presence: true, inclusion: { in: VALID_MUSCLES }
  validates :movement_pattern, presence: true, inclusion: { in: VALID_MOVEMENTS }

  def to_catalog_entry
    ExerciseCatalog::Entry.new(
      name: name,
      primary_muscle: primary_muscle,
      secondary_muscles: [],
      movement_pattern: movement_pattern,
      equipment_type: equipment_type || "other",
      neural_load: (neural_load || "low").to_sym
    )
  end
end
