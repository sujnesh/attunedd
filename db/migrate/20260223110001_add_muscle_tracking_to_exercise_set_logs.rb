class AddMuscleTrackingToExerciseSetLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :exercise_set_logs, :muscle_group, :string
    add_column :exercise_set_logs, :movement_pattern, :string
    add_index :exercise_set_logs, :muscle_group
  end
end
