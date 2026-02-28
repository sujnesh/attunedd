class AddPenaltyFieldsToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :policy_penalties, :jsonb, default: []
    add_column :workout_logs, :raw_metrics, :jsonb, default: {}
  end
end
