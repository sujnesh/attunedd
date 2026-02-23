require "rails_helper"

RSpec.describe ExerciseSetLog, type: :model do
  describe "associations" do
    it "belongs to workout_log" do
      wl = create(:workout_log)
      set = create(:exercise_set_log, workout_log: wl)
      expect(set.workout_log).to eq(wl)
    end
  end

  describe "validations" do
    let(:workout_log) { create(:workout_log) }

    it "requires exercise_name" do
      set = build(:exercise_set_log, workout_log: workout_log, exercise_name: nil)
      expect(set).not_to be_valid
    end

    it "requires set_number" do
      set = build(:exercise_set_log, workout_log: workout_log, set_number: nil)
      expect(set).not_to be_valid
    end
  end

  describe "#e1rm" do
    let(:workout_log) { create(:workout_log) }

    it "calculates estimated 1RM using Epley formula" do
      set = build(:exercise_set_log, workout_log: workout_log, weight: 135.0, reps: 10)
      # 135 * (1 + 10/30) = 135 * 1.333 = 180
      expect(set.e1rm).to be_within(0.01).of(180.0)
    end

    it "returns nil for bodyweight exercises (no weight)" do
      set = build(:exercise_set_log, workout_log: workout_log, weight: nil, reps: 10)
      expect(set.e1rm).to be_nil
    end

    it "returns nil when weight is zero" do
      set = build(:exercise_set_log, workout_log: workout_log, weight: 0, reps: 10)
      expect(set.e1rm).to be_nil
    end

    it "returns nil when reps is zero" do
      set = build(:exercise_set_log, workout_log: workout_log, weight: 135.0, reps: 0)
      expect(set.e1rm).to be_nil
    end
  end
end
