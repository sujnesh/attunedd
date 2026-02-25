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

    trait :free_form do
      planned_session { nil }
      coaching_mode { nil }
      projected_adaptation_score { 85 }
      risk_band { "optimal" }
      policy_reasons { [] }
      policy_caps { {} }
    end

    trait :with_optimal_caps do
      policy_caps { { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false, max_cardio_zone: 5 } }
    end

    trait :with_suboptimal_caps do
      policy_caps { { max_rpe: 8, max_allowed_stress_pct: 85, block_heavy_neural: false, max_cardio_zone: 5 } }
    end

    trait :with_high_risk_caps do
      policy_caps { { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true, max_cardio_zone: 3 } }
    end
  end
end
