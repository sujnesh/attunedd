class AddOverrideTrackingToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :override_reason, :text
    add_column :workout_logs, :override_type, :string
    add_column :workout_logs, :override_timestamp, :datetime
    add_column :workout_logs, :session_override_count, :integer, default: 0, null: false
    add_column :exercise_set_logs, :cap_override, :boolean, default: false, null: false
  end
end
