FactoryBot.define do
  factory :workout_preference do
    user { nil }
    days_per_week { 1 }
    training_type { 1 }
    session_minutes { 1 }
    experience_level { 1 }
    equipment { 1 }
    constraints { "MyText" }
    primary_goal { 1 }
  end
end
