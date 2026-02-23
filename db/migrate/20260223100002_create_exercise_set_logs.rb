class CreateExerciseSetLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :exercise_set_logs do |t|
      t.references :workout_log, null: false, foreign_key: true
      t.string :exercise_name, null: false
      t.integer :set_number, null: false
      t.float :weight
      t.integer :reps
      t.float :rpe
      t.float :stress_units, default: 0.0
      t.string :block_name
      t.integer :exercise_index

      t.timestamps
    end

    add_index :exercise_set_logs, [:workout_log_id, :exercise_name, :set_number], name: "idx_set_logs_on_workout_exercise_set"
  end
end
