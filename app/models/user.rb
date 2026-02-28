class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_secure_token :api_token

  validate :password_complexity, if: -> { password.present? }

  private def password_complexity
    return if password.length >= 8 &&
              password.match?(/[a-z]/) &&
              password.match?(/[A-Z]/) &&
              password.match?(/\d/)

    errors.add(:password, "must be at least 8 characters with uppercase, lowercase, and a number")
  end

  enum :training_mode, { clean_slate: 0, import_recent_workouts: 1, import_existing_plan: 2, guidance_mode: 3 }

  has_one :workout_preference, dependent: :destroy
  has_one :whoop_connection, dependent: :destroy
  has_many :plans, dependent: :destroy
  has_many :whoop_cycles, dependent: :destroy
  has_many :whoop_sleeps, dependent: :destroy
  has_many :whoop_workouts, dependent: :destroy
  has_many :workout_logs, dependent: :destroy
  has_many :custom_exercises, dependent: :destroy
  has_many :mobile_events, dependent: :destroy

  TOKEN_LIFETIME = 7.days

  def issue_token!
    regenerate_api_token
    update!(token_expires_at: TOKEN_LIFETIME.from_now)
    api_token
  end

  def token_valid?
    api_token.present? && token_expires_at.present? && token_expires_at > Time.current
  end

  def active_plan
    plans.find_by(active: true)
  end

  def onboarded?
    if guidance_mode?
      workout_preference.present?
    else
      workout_preference.present? && active_plan.present?
    end
  end

  def whoop_connected?
    whoop_connection&.connected?
  end

  def latest_recovery
    whoop_cycles.with_recovery.recent.first
  end

  def latest_sleep
    whoop_sleeps.not_naps.recent.first
  end
end
