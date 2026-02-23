class CreatePlans < ActiveRecord::Migration[8.1]
  def change
    create_table :plans do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name
      t.integer :training_type
      t.date :starts_on
      t.jsonb :plan_json
      t.boolean :active, default: true

      t.timestamps
    end
  end
end
