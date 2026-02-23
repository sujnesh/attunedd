class WhoopSleep < ApplicationRecord
  belongs_to :user

  validates :whoop_id, presence: true, uniqueness: { scope: :user_id }

  scope :recent, -> { order(start_at: :desc) }
  scope :not_naps, -> { where(is_nap: false) }
end
