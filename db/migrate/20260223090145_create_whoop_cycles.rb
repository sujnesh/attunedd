class CreateWhoopCycles < ActiveRecord::Migration[8.1]
  def change
    create_table :whoop_cycles do |t|
      t.references :user, null: false, foreign_key: true
      t.string :whoop_id
      t.datetime :start_at
      t.datetime :end_at
      t.decimal :strain
      t.decimal :kilojoule
      t.integer :avg_hr
      t.integer :max_hr
      t.integer :recovery_score
      t.decimal :hrv_rmssd_ms
      t.integer :resting_hr
      t.decimal :spo2_pct
      t.decimal :skin_temp_c
      t.string :recovery_score_state
      t.jsonb :raw_json

      t.timestamps
    end

    add_index :whoop_cycles, [:user_id, :whoop_id], unique: true
  end
end
