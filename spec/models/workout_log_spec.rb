require "rails_helper"

RSpec.describe WorkoutLog, type: :model do
  let(:user) { create(:user) }
  let(:plan) { create(:plan, user: user) }
  let(:planned_session) { create(:planned_session, plan: plan) }

  describe "associations" do
    it "belongs to user" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      expect(wl.user).to eq(user)
    end

    it "belongs to planned_session" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      expect(wl.planned_session).to eq(planned_session)
    end

    it "has many exercise_set_logs" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      set1 = create(:exercise_set_log, workout_log: wl, set_number: 1)
      set2 = create(:exercise_set_log, workout_log: wl, set_number: 2)

      expect(wl.exercise_set_logs).to include(set1, set2)
    end

    it "destroys exercise_set_logs when destroyed" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      create(:exercise_set_log, workout_log: wl)

      expect { wl.destroy }.to change(ExerciseSetLog, :count).by(-1)
    end
  end

  describe "validations" do
    it "requires started_at" do
      wl = build(:workout_log, user: user, planned_session: planned_session, started_at: nil)
      expect(wl).not_to be_valid
    end
  end

  describe "enums" do
    it "defines status enum" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      expect(wl).to be_in_progress

      wl.completed!
      expect(wl).to be_completed

      wl.abandoned!
      expect(wl).to be_abandoned
    end
  end

  describe "scopes" do
    it ".recent orders by started_at desc" do
      old = create(:workout_log, user: user, planned_session: planned_session, started_at: 2.days.ago)
      new_log = create(:workout_log, user: user, planned_session: planned_session, started_at: 1.hour.ago)

      expect(WorkoutLog.recent.first).to eq(new_log)
    end

    it ".completed_in_range returns completed logs in range" do
      completed = create(:workout_log, :completed, user: user, planned_session: planned_session, completed_at: 1.day.ago)
      _old = create(:workout_log, :completed, user: user, planned_session: planned_session, completed_at: 10.days.ago)
      _in_progress = create(:workout_log, user: user, planned_session: planned_session)

      results = WorkoutLog.completed_in_range(3.days.ago..Time.current)
      expect(results).to include(completed)
      expect(results.count).to eq(1)
    end
  end

  describe "#cumulative_stress" do
    it "sums stress_units from exercise_set_logs" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      create(:exercise_set_log, workout_log: wl, stress_units: 100.0)
      create(:exercise_set_log, workout_log: wl, stress_units: 150.0, set_number: 2)

      expect(wl.cumulative_stress).to eq(250.0)
    end
  end

  describe "#stress_ratio" do
    it "returns actual/allowed ratio" do
      wl = create(:workout_log, user: user, planned_session: planned_session, actual_stress: 85.0, allowed_stress: 100.0)
      expect(wl.stress_ratio).to eq(0.85)
    end

    it "returns 0 when allowed_stress is zero" do
      wl = create(:workout_log, user: user, planned_session: planned_session, allowed_stress: 0.0)
      expect(wl.stress_ratio).to eq(0.0)
    end
  end

  describe "#strength_session?" do
    it "returns true for non-cardio sessions" do
      wl = create(:workout_log, user: user, planned_session: planned_session)
      expect(wl.strength_session?).to be true
    end

    it "returns false for cardio sessions" do
      cardio_session = create(:planned_session, :cardio, plan: plan)
      wl = create(:workout_log, user: user, planned_session: cardio_session)
      expect(wl.strength_session?).to be false
    end
  end
end
