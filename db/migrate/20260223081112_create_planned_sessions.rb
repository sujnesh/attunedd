class CreatePlannedSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :planned_sessions do |t|
      t.references :plan, null: false, foreign_key: true
      t.date :date
      t.string :session_type
      t.jsonb :session_json

      t.timestamps
    end

    add_index :planned_sessions, [:plan_id, :date]
  end
end
