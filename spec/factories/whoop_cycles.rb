FactoryBot.define do
  factory :whoop_cycle do
    user
    sequence(:whoop_id) { |n| "cycle_#{n}" }
    start_at { 1.day.ago }
    end_at { Time.current }
    strain { 12.5 }
    kilojoule { 2500.0 }
    avg_hr { 72 }
    max_hr { 165 }
    recovery_score { 75 }
    hrv_rmssd_ms { 45.2 }
    resting_hr { 58 }
    spo2_pct { 97.0 }
    skin_temp_c { 33.5 }
    recovery_score_state { "GREEN" }
  end
end
