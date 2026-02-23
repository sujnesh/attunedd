class PlanAdjustment < ApplicationRecord
  belongs_to :plan

  enum :adjustment_type, { volume_increase: 0, hold: 1, deload: 2, restore: 3 }

  validates :adjustment_type, presence: true
  validates :week_of, presence: true

  scope :for_week, ->(date) { where(week_of: date.beginning_of_week) }
end
