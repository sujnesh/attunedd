class WhoopWorkout < ApplicationRecord
  belongs_to :user

  validates :whoop_id, presence: true, uniqueness: { scope: :user_id }

  scope :recent, -> { order(start_at: :desc) }
end
