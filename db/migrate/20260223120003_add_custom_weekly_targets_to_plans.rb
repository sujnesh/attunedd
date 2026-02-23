class AddCustomWeeklyTargetsToPlans < ActiveRecord::Migration[8.1]
  def change
    add_column :plans, :custom_weekly_targets, :jsonb
  end
end
