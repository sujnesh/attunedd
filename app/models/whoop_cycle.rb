class WhoopCycle < ApplicationRecord
  belongs_to :user

  validates :whoop_id, presence: true, uniqueness: { scope: :user_id }

  scope :recent, -> { order(start_at: :desc) }
  scope :with_recovery, -> { where.not(recovery_score: nil) }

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

end
