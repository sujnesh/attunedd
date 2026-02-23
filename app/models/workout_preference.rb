class WorkoutPreference < ApplicationRecord
  belongs_to :user

  enum :training_type, { bodybuilding: 0, running: 1, hybrid: 2 }
  enum :experience_level, { beginner: 0, intermediate: 1, advanced: 2 }
  enum :equipment, { gym: 0, home: 1, minimal: 2 }
  enum :primary_goal, { fat_loss: 0, hypertrophy: 1, strength: 2, endurance: 3 }

  validates :days_per_week, presence: true, inclusion: { in: 3..6 }
  validates :training_type, presence: true
  validates :session_minutes, presence: true, inclusion: { in: 30..120 }
  validates :experience_level, presence: true
  validates :equipment, presence: true
  validates :primary_goal, presence: true
end
