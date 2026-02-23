FactoryBot.define do
  factory :workout_log do
    user
    planned_session
    started_at { Time.current }
    planned_stress { 100.0 }
    allowed_stress { 100.0 }
    actual_stress { 0.0 }
    capacity_score { 1.0 }
    status { :in_progress }

    trait :completed do
      status { :completed }
      completed_at { Time.current }
      actual_stress { 85.0 }
    end

    trait :abandoned do
      status { :abandoned }
      completed_at { Time.current }
      actual_stress { 30.0 }
    end

    trait :overridden do
      override_flag { true }
      coaching_mode { "fatigue_management" }
    end
  end
end
