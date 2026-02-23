class AddCoachingFieldsToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :override_flag, :boolean, default: false, null: false
    add_column :workout_logs, :coaching_mode, :string
  end
end
