FactoryBot.define do
  factory :whoop_sleep do
    user
    sequence(:whoop_id) { |n| "sleep_#{n}" }
    start_at { 8.hours.ago }
    end_at { Time.current }
    is_nap { false }
    sleep_performance_pct { 85.0 }
    sleep_consistency_pct { 72.0 }
    sleep_efficiency_pct { 91.0 }
    respiratory_rate { 15.2 }
  end
end
