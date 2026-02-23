class WhoopConnection < ApplicationRecord
  belongs_to :user

  has_encrypted :access_token, :refresh_token

  enum :status, { connected: 0, disconnected: 1, error: 2 }

  validates :user_id, uniqueness: true

  def token_expired?
    access_token_expires_at.present? && access_token_expires_at <= Time.current
  end

  def token_expiring_soon?(buffer = 5.minutes)
    access_token_expires_at.present? && access_token_expires_at <= buffer.from_now
  end
end
