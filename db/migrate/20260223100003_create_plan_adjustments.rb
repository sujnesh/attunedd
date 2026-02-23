class CreatePlanAdjustments < ActiveRecord::Migration[8.1]
  def change
    create_table :plan_adjustments do |t|
      t.references :plan, null: false, foreign_key: true
      t.integer :adjustment_type, null: false
      t.jsonb :details_json, default: {}
      t.jsonb :previous_plan_json
      t.date :week_of, null: false
      t.datetime :applied_at

      t.timestamps
    end

    add_index :plan_adjustments, [:plan_id, :week_of]
  end
end
