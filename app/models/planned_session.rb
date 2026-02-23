class PlannedSession < ApplicationRecord
  belongs_to :plan

  validates :date, presence: true
  validates :session_type, presence: true
  validates :session_json, presence: true

  delegate :user, to: :plan

  def rest_day?
    session_type == "rest"
  end
end
