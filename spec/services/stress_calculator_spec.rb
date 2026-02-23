require "rails_helper"

RSpec.describe StressCalculator do
  describe ".set_stress" do
    it "calculates stress for a single set" do
      # 135 * 8 * (1 + (10-7)*0.05) = 1080 * 1.15 = 1242
      result = StressCalculator.set_stress(weight: 135, reps: 8, rpe: 7)
      expect(result).to be_within(0.01).of(1242.0)
    end

    it "returns higher stress for higher RPE" do
      low_rpe = StressCalculator.set_stress(weight: 100, reps: 10, rpe: 6)
      high_rpe = StressCalculator.set_stress(weight: 100, reps: 10, rpe: 9)
      expect(high_rpe).to be < low_rpe  # Higher RPE = closer to failure = factor closer to 1.0
    end

    it "handles RPE of 10 (max effort)" do
      result = StressCalculator.set_stress(weight: 100, reps: 5, rpe: 10)
      # 100 * 5 * (1 + 0) = 500
      expect(result).to eq(500.0)
    end
  end

  describe ".planned_stress" do
    it "estimates stress for strength session" do
      session_json = {
        "session_type" => "upper_body",
        "blocks" => [
          {
            "name" => "Main",
            "exercises" => [
              { "name" => "Bench Press", "sets" => 3, "rep_range" => "8-10", "rpe_target" => 7.5 }
            ]
          }
        ]
      }

      result = StressCalculator.planned_stress(session_json)
      expect(result).to be > 0
    end

    it "estimates stress for cardio session" do
      session_json = {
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

      # 30 * 1.0 = 30
      result = StressCalculator.planned_stress(session_json)
      expect(result).to eq(30.0)
    end

    it "applies zone intensity factors" do
      zone2 = StressCalculator.planned_stress({
        "session_type" => "zone2_run",
        "blocks" => [{ "name" => "Main", "exercises" => [{ "duration_minutes" => 30, "zone" => "Zone 2" }] }]
      })

      zone4 = StressCalculator.planned_stress({
        "session_type" => "intervals",
        "blocks" => [{ "name" => "Main", "exercises" => [{ "duration_minutes" => 30, "zone" => "Zone 4" }] }]
      })

      expect(zone4).to be > zone2
    end

    it "returns 0 for nil or empty session_json" do
      expect(StressCalculator.planned_stress(nil)).to eq(0.0)
      expect(StressCalculator.planned_stress({})).to eq(0.0)
    end

    it "uses default RPE 7 when rpe_target is missing" do
      session_json = {
        "session_type" => "upper_body",
        "blocks" => [
          { "name" => "Main", "exercises" => [{ "name" => "Push-ups", "sets" => 3, "rep_range" => "10-12" }] }
        ]
      }

      result = StressCalculator.planned_stress(session_json)
      expect(result).to be > 0
    end
  end

  describe ".cardio_type?" do
    it "returns true for cardio session types" do
      %w[zone2_run intervals tempo long_run].each do |type|
        expect(StressCalculator.cardio_type?(type)).to be true
      end
    end

    it "returns false for strength session types" do
      %w[upper_body lower_body push pull legs full_body].each do |type|
        expect(StressCalculator.cardio_type?(type)).to be false
      end
    end
  end
end
