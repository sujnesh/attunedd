FactoryBot.define do
  factory :plan_adjustment do
    plan
    adjustment_type { :hold }
    details_json { { type: :hold, reason: "Maintaining current volume" } }
    week_of { Date.current.beginning_of_week }
    applied_at { Time.current }
  end
end
