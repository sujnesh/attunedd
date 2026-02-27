class AddMobileLocalIdToWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :workout_logs, :mobile_local_id, :string
    add_index :workout_logs, [:user_id, :mobile_local_id], unique: true, where: "mobile_local_id IS NOT NULL"
  end
end
