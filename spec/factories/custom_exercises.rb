FactoryBot.define do
  factory :custom_exercise do
    user
    sequence(:name) { |n| "Custom Exercise #{n}" }
    primary_muscle { "chest" }
    movement_pattern { "horizontal_push" }
    equipment_type { "other" }
    neural_load { "low" }
  end
end
