FactoryBot.define do
  factory :whoop_workout do
    user
    sequence(:whoop_id) { |n| "workout_#{n}" }
    sport_name { "1" }
    start_at { 2.hours.ago }
    end_at { 1.hour.ago }
    strain { 8.5 }
    avg_hr { 135 }
    max_hr { 175 }
    kilojoule { 800.0 }
  end
end
