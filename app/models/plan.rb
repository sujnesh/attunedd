class Plan < ApplicationRecord
  belongs_to :user
  has_many :planned_sessions, dependent: :destroy
  has_many :plan_adjustments, dependent: :destroy

  enum :training_type, { bodybuilding: 0, running: 1, hybrid: 2 }

  validates :name, presence: true
  validates :training_type, presence: true
  validates :starts_on, presence: true

  scope :active, -> { where(active: true) }
end
