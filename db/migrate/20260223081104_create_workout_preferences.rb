class CreateWorkoutPreferences < ActiveRecord::Migration[8.1]
  def change
    create_table :workout_preferences do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :days_per_week
      t.integer :training_type
      t.integer :session_minutes
      t.integer :experience_level
      t.integer :equipment
      t.text :constraints
      t.integer :primary_goal

      t.timestamps
    end
  end
end
