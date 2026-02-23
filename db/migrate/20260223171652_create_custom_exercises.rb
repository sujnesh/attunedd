class CreateCustomExercises < ActiveRecord::Migration[8.1]
  def change
    create_table :custom_exercises do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :primary_muscle, null: false
      t.string :movement_pattern, null: false
      t.string :equipment_type, default: "other"
      t.string :neural_load, default: "low"
      t.timestamps
    end
    add_index :custom_exercises, [:user_id, :name], unique: true
  end
end
