class AddTrainingContextToWorkoutPreferences < ActiveRecord::Migration[8.0]
  def change
    add_column :workout_preferences, :training_history, :text, null: true
    add_column :workout_preferences, :current_lifts, :jsonb, null: true, default: {}
  end
end
