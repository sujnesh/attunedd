FactoryBot.define do
  factory :exercise_set_log do
    workout_log
    exercise_name { "Bench Press" }
    set_number { 1 }
    weight { 135.0 }
    reps { 8 }
    rpe { 7.0 }
    stress_units { 135.0 * 8 * (1 + (10 - 7.0) * 0.05) }
    muscle_group { nil }
    movement_pattern { nil }

    trait :with_muscle_data do
      muscle_group { "chest" }
      movement_pattern { "horizontal_push" }
    end

    trait :overridden do
      cap_override { true }
    end
  end
end
