class CreateWhoopSleeps < ActiveRecord::Migration[8.1]
  def change
    create_table :whoop_sleeps do |t|
      t.references :user, null: false, foreign_key: true
      t.string :whoop_id
      t.datetime :start_at
      t.datetime :end_at
      t.boolean :is_nap
      t.decimal :sleep_performance_pct
      t.decimal :sleep_consistency_pct
      t.decimal :sleep_efficiency_pct
      t.decimal :respiratory_rate
      t.jsonb :raw_json

      t.timestamps
    end

    add_index :whoop_sleeps, [:user_id, :whoop_id], unique: true
  end
end
