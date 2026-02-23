FactoryBot.define do
  factory :planned_session do
    plan { nil }
    date { "2026-02-23" }
    session_type { "MyString" }
    session_json { "" }
  end
end
