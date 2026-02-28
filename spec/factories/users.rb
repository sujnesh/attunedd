FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@example.com" }
    password { "Password1" }
    token_expires_at { 7.days.from_now }
  end
end
