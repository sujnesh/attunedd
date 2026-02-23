FactoryBot.define do
  factory :planned_session do
    plan
    date { Date.current }
    session_type { "upper_body" }
    session_json do
      {
        "session_type" => "upper_body",
        "blocks" => [
          {
            "name" => "Main",
            "exercises" => [
              { "name" => "Bench Press", "sets" => 4, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 },
              { "name" => "Barbell Row", "sets" => 4, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 },
              { "name" => "Overhead Press", "sets" => 3, "rep_range" => "8-12", "rpe_target" => 7.0, "rest_seconds" => 90 }
            ]
          }
        ]
      }
    end

    trait :rest_day do
      session_type { "rest" }
      session_json { { "session_type" => "rest" } }
    end

    trait :cardio do
      session_type { "zone2_run" }
      session_json do
        {
          "session_type" => "zone2_run",
          "blocks" => [
            {
              "name" => "Main",
              "exercises" => [
                { "name" => "Easy Run", "duration_minutes" => 30, "zone" => "Zone 2" }
              ]
            }
          ]
        }
      end
    end
  end
end
