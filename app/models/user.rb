class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_one :workout_preference, dependent: :destroy
  has_many :plans, dependent: :destroy

  def active_plan
    plans.find_by(active: true)
  end

  def onboarded?
    workout_preference.present? && active_plan.present?
  end
end
