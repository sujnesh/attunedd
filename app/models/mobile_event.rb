class MobileEvent < ApplicationRecord
  belongs_to :user

  validates :event_id, presence: true
  validates :event_type, presence: true
  validates :event_id, uniqueness: { scope: :user_id }
end
