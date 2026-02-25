class WhoopCycle < ApplicationRecord
  belongs_to :user

  validates :whoop_id, presence: true, uniqueness: { scope: :user_id }

  scope :recent, -> { order(start_at: :desc) }
  scope :with_recovery, -> { where.not(recovery_score: nil) }

  after_commit :bust_coach_decision_cache

  def recovery_color
    return nil unless recovery_score

    if recovery_score >= 67
      "green"
    elsif recovery_score >= 34
      "yellow"
    else
      "red"
    end
  end

  private

  def bust_coach_decision_cache
    CoachDecisionPresenter.bust_cache(user)
  end
end
