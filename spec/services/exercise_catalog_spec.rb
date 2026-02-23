require "rails_helper"

RSpec.describe ExerciseCatalog do
  describe ".lookup" do
    it "returns an Entry for a known exercise" do
      entry = ExerciseCatalog.lookup("Barbell Bench Press")

      expect(entry).to be_a(ExerciseCatalog::Entry)
      expect(entry.name).to eq("Barbell Bench Press")
      expect(entry.primary_muscle).to eq("chest")
      expect(entry.secondary_muscles).to contain_exactly("triceps", "front_delts")
      expect(entry.movement_pattern).to eq("horizontal_push")
      expect(entry.equipment_type).to eq("barbell")
      expect(entry.neural_load).to eq(:high)
    end

    it "returns nil for unknown exercises" do
      expect(ExerciseCatalog.lookup("Imaginary Exercise")).to be_nil
    end

    it "covers all gym exercises from PlanGenerator" do
      plan_generator_exercises = %w[
        Barbell\ Back\ Squat Barbell\ Bench\ Press Barbell\ Row Overhead\ Press
        Romanian\ Deadlift Deadlift Front\ Squat Incline\ Dumbbell\ Press
        Dumbbell\ Bench\ Press Dumbbell\ Shoulder\ Press Dumbbell\ Lunges Pull-ups
        Lateral\ Raise Face\ Pulls Bicep\ Curls Seated\ Cable\ Row Leg\ Press
        Walking\ Lunges Leg\ Curls Calf\ Raises Hip\ Thrust Bulgarian\ Split\ Squat
        Leg\ Extension Cable\ Flyes Tricep\ Pushdowns Overhead\ Tricep\ Extension
        Barbell\ Curls Hammer\ Curls Rear\ Delt\ Flyes Lat\ Pulldown
      ]

      plan_generator_exercises.each do |name|
        entry = ExerciseCatalog.lookup(name)
        expect(entry).not_to be_nil, "Expected catalog entry for '#{name}'"
        expect(entry.primary_muscle).to be_present
        expect(entry.movement_pattern).to be_present
      end
    end

    it "covers home equipment swaps from PlanGenerator" do
      home_swaps = %w[
        Push-ups\ /\ Dumbbell\ Floor\ Press
        Goblet\ Squat\ /\ Bulgarian\ Split\ Squat
        Dumbbell\ Romanian\ Deadlift
        Goblet\ Squat\ /\ Step-ups
        Resistance\ Band\ Pulldown
        Dumbbell\ Flyes
        Dumbbell\ Row\ (Supported)
        Nordic\ Curl\ /\ Slider\ Curl
        Sissy\ Squat\ /\ Wall\ Sit
        Diamond\ Push-ups\ /\ Band\ Pushdowns
        Band\ Pull-aparts
      ]

      home_swaps.each do |name|
        entry = ExerciseCatalog.lookup(name)
        expect(entry).not_to be_nil, "Expected catalog entry for '#{name}'"
      end
    end

    it "covers minimal equipment swaps from PlanGenerator" do
      minimal_swaps = %w[
        Push-ups Bodyweight\ Squat\ /\ Pistol\ Squat Single-Leg\ Deadlift
        Pike\ Push-ups Inverted\ Row Jump\ Squats Pull-ups\ /\ Inverted\ Row
        Decline\ Push-ups Wide\ Push-ups Nordic\ Curl Sissy\ Squat
        Diamond\ Push-ups Bodyweight\ Skull\ Crushers Band\ Pull-aparts\ /\ YTW
        Band\ Lateral\ Raise Chin-ups Neutral\ Grip\ Chin-ups Push-up\ Variations
        Bodyweight\ Lunges Goblet\ Squat Glute\ Bridge
        Bodyweight\ Bulgarian\ Split\ Squat Single-Leg\ Calf\ Raise
      ]

      minimal_swaps.each do |name|
        entry = ExerciseCatalog.lookup(name)
        expect(entry).not_to be_nil, "Expected catalog entry for '#{name}'"
      end
    end
  end

  describe ".for_muscle" do
    it "returns exercises targeting a muscle as primary" do
      chest_exercises = ExerciseCatalog.for_muscle("chest")

      expect(chest_exercises).to include(
        have_attributes(name: "Barbell Bench Press", primary_muscle: "chest")
      )
    end

    it "includes exercises where muscle is secondary" do
      triceps_exercises = ExerciseCatalog.for_muscle("triceps")

      expect(triceps_exercises).to include(
        have_attributes(name: "Barbell Bench Press")  # triceps is secondary
      )
    end

    it "returns empty array for unknown muscle" do
      expect(ExerciseCatalog.for_muscle("abs")).to eq([])
    end
  end

  describe ".compatible_swaps" do
    it "returns exercises with the same movement_pattern" do
      swaps = ExerciseCatalog.compatible_swaps("Barbell Bench Press")

      swaps.each do |swap|
        expect(swap.movement_pattern).to eq("horizontal_push")
      end
    end

    it "excludes the original exercise" do
      swaps = ExerciseCatalog.compatible_swaps("Barbell Bench Press")

      expect(swaps.map(&:name)).not_to include("Barbell Bench Press")
    end

    it "filters by equipment when specified" do
      swaps = ExerciseCatalog.compatible_swaps("Barbell Bench Press", equipment: "bodyweight")

      expect(swaps).to be_present
      swaps.each do |swap|
        expect(%w[bodyweight band dumbbell]).to include(swap.equipment_type)
      end
    end

    it "returns empty for unknown exercises" do
      expect(ExerciseCatalog.compatible_swaps("Nonexistent")).to eq([])
    end

    it "sorts same primary_muscle first" do
      swaps = ExerciseCatalog.compatible_swaps("Barbell Bench Press")

      chest_idx = swaps.index { |e| e.primary_muscle == "chest" }
      non_chest_idx = swaps.index { |e| e.primary_muscle != "chest" }

      expect(chest_idx).to be < non_chest_idx if chest_idx && non_chest_idx
    end
  end

  describe ".lookup_for_user" do
    let(:user) { create(:user) }

    it "finds standard catalog exercises" do
      entry = ExerciseCatalog.lookup_for_user("Barbell Bench Press", user)
      expect(entry).not_to be_nil
      expect(entry.name).to eq("Barbell Bench Press")
    end

    it "finds exercises case-insensitively" do
      entry = ExerciseCatalog.lookup_for_user("barbell bench press", user)
      expect(entry).not_to be_nil
      expect(entry.name).to eq("Barbell Bench Press")
    end

    it "finds custom exercises for the user" do
      create(:custom_exercise, user: user, name: "Zercher Squat", primary_muscle: "quads", movement_pattern: "squat")
      entry = ExerciseCatalog.lookup_for_user("Zercher Squat", user)
      expect(entry).not_to be_nil
      expect(entry.name).to eq("Zercher Squat")
      expect(entry.primary_muscle).to eq("quads")
    end

    it "returns nil for unknown exercises" do
      entry = ExerciseCatalog.lookup_for_user("Nonexistent Exercise", user)
      expect(entry).to be_nil
    end

    it "works with nil user" do
      entry = ExerciseCatalog.lookup_for_user("Barbell Bench Press", nil)
      expect(entry).not_to be_nil
    end
  end

  describe ".all_for_user" do
    let(:user) { create(:user) }

    it "includes all standard exercises" do
      all = ExerciseCatalog.all_for_user(user)
      expect(all.size).to be >= ExerciseCatalog::EXERCISES.size
    end

    it "includes custom exercises for the user" do
      create(:custom_exercise, user: user, name: "My Custom Move", primary_muscle: "chest", movement_pattern: "horizontal_push")
      all = ExerciseCatalog.all_for_user(user)
      names = all.map(&:name)
      expect(names).to include("My Custom Move")
    end

    it "works with nil user" do
      all = ExerciseCatalog.all_for_user(nil)
      expect(all.size).to eq(ExerciseCatalog::EXERCISES.size)
    end
  end

  describe ".heavy_neural?" do
    it "returns true for heavy compound lifts" do
      expect(ExerciseCatalog.heavy_neural?("Barbell Back Squat")).to be true
      expect(ExerciseCatalog.heavy_neural?("Deadlift")).to be true
      expect(ExerciseCatalog.heavy_neural?("Barbell Bench Press")).to be true
      expect(ExerciseCatalog.heavy_neural?("Front Squat")).to be true
    end

    it "returns false for non-heavy exercises" do
      expect(ExerciseCatalog.heavy_neural?("Lateral Raise")).to be false
      expect(ExerciseCatalog.heavy_neural?("Bicep Curls")).to be false
      expect(ExerciseCatalog.heavy_neural?("Pull-ups")).to be false
    end
  end
end
