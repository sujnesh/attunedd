class PlannedSession < ApplicationRecord
  belongs_to :plan

  validates :date, presence: true
  validates :session_type, presence: true
  validates :session_json, presence: true

  has_many :workout_logs

  delegate :user, to: :plan

  def rest_day?
    session_type == "rest"
  end

  def active_workout_log
    workout_logs.in_progress.order(started_at: :desc).first
  end

  def completed_workout_log
    workout_logs.completed.order(completed_at: :desc).first
  end
end
