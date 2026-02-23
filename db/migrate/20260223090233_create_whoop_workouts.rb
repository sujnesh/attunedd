class CreateWhoopWorkouts < ActiveRecord::Migration[8.1]
  def change
    create_table :whoop_workouts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :whoop_id
      t.string :sport_name
      t.datetime :start_at
      t.datetime :end_at
      t.decimal :strain
      t.integer :avg_hr
      t.integer :max_hr
      t.decimal :kilojoule
      t.decimal :distance_m
      t.jsonb :zone_durations
      t.jsonb :raw_json

      t.timestamps
    end

    add_index :whoop_workouts, [:user_id, :whoop_id], unique: true
  end
end
