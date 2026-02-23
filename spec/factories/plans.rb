FactoryBot.define do
  factory :plan do
    user { nil }
    name { "MyString" }
    training_type { 1 }
    starts_on { "2026-02-23" }
    plan_json { "" }
    active { false }
  end
end
