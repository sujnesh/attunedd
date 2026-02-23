class AddPolicyFieldsToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :projected_adaptation_score, :integer
    add_column :workout_logs, :risk_band, :string
    add_column :workout_logs, :policy_reasons, :jsonb, default: []
    add_column :workout_logs, :policy_caps, :jsonb, default: {}
    add_column :workout_logs, :override_count_snapshot, :integer
  end
end
