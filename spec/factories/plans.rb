FactoryBot.define do
  factory :plan do
    user
    name { "Test Plan" }
    training_type { :bodybuilding }
    starts_on { Date.current.beginning_of_week }
    plan_json do
      [
        { "session_type" => "upper_body", "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Bench Press", "sets" => 4, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 },
            { "name" => "Barbell Row", "sets" => 4, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 },
            { "name" => "Overhead Press", "sets" => 3, "rep_range" => "8-12", "rpe_target" => 7.0, "rest_seconds" => 90 }
          ] }
        ] },
        { "session_type" => "lower_body", "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Squat", "sets" => 4, "rep_range" => "6-8", "rpe_target" => 8.0, "rest_seconds" => 180 },
            { "name" => "Romanian Deadlift", "sets" => 3, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 }
          ] }
        ] },
        { "session_type" => "rest" },
        { "session_type" => "upper_body", "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Bench Press", "sets" => 4, "rep_range" => "8-10", "rpe_target" => 7.5, "rest_seconds" => 120 }
          ] }
        ] },
        { "session_type" => "lower_body", "blocks" => [
          { "name" => "Main", "exercises" => [
            { "name" => "Squat", "sets" => 4, "rep_range" => "6-8", "rpe_target" => 8.0, "rest_seconds" => 180 }
          ] }
        ] },
        { "session_type" => "rest" },
        { "session_type" => "rest" }
      ]
    end
    active { true }
  end
end
