require "rails_helper"

RSpec.describe WeeklyTargets do
  describe ".for" do
    it "returns targets for bodybuilding/hypertrophy" do
      targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")

      expect(targets).to be_a(Hash)
      expect(targets["chest"]).to eq(12)
      expect(targets["back"]).to eq(14)
      expect(targets["quads"]).to eq(12)
      expect(targets["biceps"]).to eq(10)
      expect(targets["triceps"]).to eq(10)
    end

    it "returns targets for bodybuilding/strength" do
      targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "strength")

      expect(targets["chest"]).to eq(10)
      expect(targets["back"]).to eq(12)
    end

    it "returns empty hash for running" do
      %w[hypertrophy strength fat_loss endurance].each do |goal|
        targets = WeeklyTargets.for(training_type: "running", primary_goal: goal)
        expect(targets).to eq({})
      end
    end

    it "returns reduced targets for hybrid" do
      hybrid = WeeklyTargets.for(training_type: "hybrid", primary_goal: "hypertrophy")
      bb = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")

      hybrid.each do |muscle, target|
        expect(target).to be <= bb[muscle], "Hybrid #{muscle} (#{target}) should be <= bodybuilding (#{bb[muscle]})"
      end
    end

    it "covers all 12 training_type/goal combinations" do
      %w[bodybuilding running hybrid].each do |tt|
        %w[fat_loss hypertrophy strength endurance].each do |goal|
          targets = WeeklyTargets.for(training_type: tt, primary_goal: goal)
          expect(targets).to be_a(Hash), "Missing targets for #{tt}/#{goal}"
        end
      end
    end

    it "works with symbol arguments" do
      targets = WeeklyTargets.for(training_type: :bodybuilding, primary_goal: :hypertrophy)
      expect(targets["chest"]).to eq(12)
    end

    it "returns empty hash for unknown combination" do
      expect(WeeklyTargets.for(training_type: "unknown", primary_goal: "unknown")).to eq({})
    end

    it "includes all 11 muscle groups for bodybuilding" do
      targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")

      expected_muscles = %w[chest back quads hamstrings glutes front_delts side_delts rear_delts biceps triceps calves]
      expect(targets.keys).to match_array(expected_muscles)
    end
  end
end
