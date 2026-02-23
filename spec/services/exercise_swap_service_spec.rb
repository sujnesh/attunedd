require "rails_helper"

RSpec.describe ExerciseSwapService do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, days_per_week: 4, session_minutes: 60, equipment: :gym, experience_level: :intermediate) }

  subject { ExerciseSwapService.new(user) }

  describe "#swaps_for" do
    it "returns exercises with the same movement_pattern" do
      swaps = subject.swaps_for("Barbell Bench Press")

      expect(swaps).to be_present
      swaps.each do |swap|
        expect(swap.movement_pattern).to eq("horizontal_push")
      end
    end

    it "excludes the original exercise" do
      swaps = subject.swaps_for("Barbell Bench Press")

      expect(swaps.map(&:name)).not_to include("Barbell Bench Press")
    end

    it "returns deterministic order" do
      first_call = subject.swaps_for("Barbell Bench Press").map(&:name)
      second_call = subject.swaps_for("Barbell Bench Press").map(&:name)

      expect(first_call).to eq(second_call)
    end

    it "returns empty array for unknown exercises" do
      expect(subject.swaps_for("Imaginary Exercise")).to eq([])
    end

    it "sorts same primary_muscle first" do
      swaps = subject.swaps_for("Barbell Bench Press")

      chest_first = swaps.take_while { |e| e.primary_muscle == "chest" }
      expect(chest_first).to be_present
    end

    context "with bodyweight equipment" do
      let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, days_per_week: 4, session_minutes: 60, equipment: :minimal, experience_level: :intermediate) }

      it "filters by compatible equipment" do
        swaps = subject.swaps_for("Barbell Bench Press")

        swaps.each do |swap|
          expect(%w[bodyweight band dumbbell]).to include(swap.equipment_type)
        end
      end
    end
  end
end
