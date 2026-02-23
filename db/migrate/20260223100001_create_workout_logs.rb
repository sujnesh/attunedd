class CreateWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :workout_logs do |t|
      t.references :user, null: false, foreign_key: true
      t.references :planned_session, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :completed_at
      t.float :planned_stress
      t.float :allowed_stress
      t.float :actual_stress, default: 0.0
      t.float :capacity_score
      t.integer :status, default: 0, null: false

      t.timestamps
    end

    add_index :workout_logs, [:user_id, :planned_session_id]
    add_index :workout_logs, [:user_id, :status]
  end
end
