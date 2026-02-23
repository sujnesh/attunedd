require "rails_helper"

RSpec.describe CustomExercise, type: :model do
  let(:user) { create(:user) }

  describe "validations" do
    it "is valid with valid attributes" do
      exercise = build(:custom_exercise, user: user)
      expect(exercise).to be_valid
    end

    it "requires a name" do
      exercise = build(:custom_exercise, user: user, name: nil)
      expect(exercise).not_to be_valid
      expect(exercise.errors[:name]).to include("can't be blank")
    end

    it "requires primary_muscle to be in VALID_MUSCLES" do
      exercise = build(:custom_exercise, user: user, primary_muscle: "abs")
      expect(exercise).not_to be_valid
      expect(exercise.errors[:primary_muscle]).to include("is not included in the list")
    end

    it "requires movement_pattern to be in VALID_MOVEMENTS" do
      exercise = build(:custom_exercise, user: user, movement_pattern: "flying")
      expect(exercise).not_to be_valid
      expect(exercise.errors[:movement_pattern]).to include("is not included in the list")
    end

    it "enforces name uniqueness scoped to user (case-insensitive)" do
      create(:custom_exercise, user: user, name: "My Press")
      duplicate = build(:custom_exercise, user: user, name: "my press")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to include("has already been taken")
    end

    it "allows same name for different users" do
      other_user = create(:user)
      create(:custom_exercise, user: user, name: "My Press")
      exercise = build(:custom_exercise, user: other_user, name: "My Press")
      expect(exercise).to be_valid
    end
  end

  describe "#to_catalog_entry" do
    it "returns an ExerciseCatalog::Entry" do
      exercise = create(:custom_exercise, user: user, name: "Zercher Squat", primary_muscle: "quads", movement_pattern: "squat", equipment_type: "barbell")
      entry = exercise.to_catalog_entry

      expect(entry).to be_a(ExerciseCatalog::Entry)
      expect(entry.name).to eq("Zercher Squat")
      expect(entry.primary_muscle).to eq("quads")
      expect(entry.movement_pattern).to eq("squat")
      expect(entry.equipment_type).to eq("barbell")
      expect(entry.neural_load).to eq(:low)
      expect(entry.secondary_muscles).to eq([])
    end
  end
end
