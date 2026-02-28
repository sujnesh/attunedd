class AddDebriefFieldsToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :score_before_completion, :integer
    add_column :workout_logs, :band_before_completion, :string
  end
end
