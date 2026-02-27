class WorkoutLog < ApplicationRecord
  belongs_to :user
  belongs_to :planned_session, optional: true
  has_many :exercise_set_logs, dependent: :destroy

  enum :status, { in_progress: 0, completed: 1, abandoned: 2 }

  validates :started_at, presence: true
  validates :mobile_local_id, uniqueness: { scope: :user_id }, allow_nil: true

  scope :recent, -> { order(started_at: :desc) }
  scope :completed_in_range, ->(range) { completed.where(completed_at: range) }

  after_commit :bust_coach_decision_cache

  def cumulative_stress
    exercise_set_logs.sum(:stress_units)
  end

  def stress_ratio
    return 0.0 if allowed_stress.nil? || allowed_stress.zero?

    actual_stress / allowed_stress
  end

  def strength_session?
    return true if planned_session.nil?

    !StressCalculator.cardio_type?(planned_session.session_type)
  end

  private

  def bust_coach_decision_cache
    CoachDecisionPresenter.bust_cache(user)
  end
end
