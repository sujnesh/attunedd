class ExerciseSetLog < ApplicationRecord
  belongs_to :workout_log

  validates :exercise_name, presence: true
  validates :set_number, presence: true

  def e1rm
    return nil unless weight && weight > 0 && reps && reps > 0

    weight * (1 + reps / 30.0)
  end
end
