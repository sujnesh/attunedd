require "rails_helper"

RSpec.describe ComplianceTracker do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, days_per_week: 4, session_minutes: 60, equipment: :gym, experience_level: :intermediate) }
  let!(:plan) { create(:plan, user: user, training_type: :bodybuilding) }

  subject { ComplianceTracker.new(user) }

  describe "#compliance_ratio" do
    it "returns 0.0 with no workout data" do
      expect(subject.compliance_ratio).to eq(0.0)
    end

    it "returns correct ratio with partial data" do
      planned_session = create(:planned_session, plan: plan)
      workout = create(:workout_log, :completed, user: user, planned_session: planned_session)

      # Log 6 chest sets (target is 12 for bodybuilding/hypertrophy)
      6.times do |i|
        create(:exercise_set_log, workout_log: workout, exercise_name: "Bench Press",
               set_number: i + 1, muscle_group: "chest", movement_pattern: "horizontal_push")
      end

      ratio = subject.compliance_ratio
      expect(ratio).to be > 0.0
      expect(ratio).to be < 1.0
    end

    it "returns 1.0+ when all targets met" do
      planned_session = create(:planned_session, plan: plan)
      workout = create(:workout_log, :completed, user: user, planned_session: planned_session)

      targets = WeeklyTargets.for(training_type: "bodybuilding", primary_goal: "hypertrophy")
      targets.each do |muscle, count|
        count.times do |i|
          create(:exercise_set_log, workout_log: workout, exercise_name: "Exercise_#{muscle}",
                 set_number: i + 1, muscle_group: muscle, movement_pattern: "isolation")
        end
      end

      expect(subject.compliance_ratio).to be >= 1.0
    end

    it "ignores workouts older than 7 days" do
      planned_session = create(:planned_session, plan: plan)
      workout = create(:workout_log, :completed, user: user, planned_session: planned_session,
                       completed_at: 8.days.ago)

      create(:exercise_set_log, workout_log: workout, exercise_name: "Bench Press",
             set_number: 1, muscle_group: "chest")

      expect(subject.compliance_ratio).to eq(0.0)
    end
  end

  describe "#status" do
    it "returns :critical with no data" do
      expect(subject.status).to eq(:critical)
    end

    it "returns :on_track when ratio >= 0.80" do
      allow(subject).to receive(:compliance_ratio).and_return(0.85)
      expect(subject.status).to eq(:on_track)
    end

    it "returns :warning when ratio is 0.60-0.79" do
      allow(subject).to receive(:compliance_ratio).and_return(0.70)
      expect(subject.status).to eq(:warning)
    end

    it "returns :critical when ratio < 0.60" do
      allow(subject).to receive(:compliance_ratio).and_return(0.50)
      expect(subject.status).to eq(:critical)
    end
  end

  describe "#breakdown" do
    it "returns per-muscle breakdown" do
      breakdown = subject.breakdown

      expect(breakdown).to be_an(Array)
      expect(breakdown.first).to include(:muscle, :target, :actual, :ratio)
    end

    it "includes all target muscles" do
      breakdown = subject.breakdown
      muscles = breakdown.map { |b| b[:muscle] }

      expect(muscles).to include("chest", "back", "quads")
    end
  end

  context "with running training type" do
    let!(:prefs) { create(:workout_preference, user: user, training_type: :running, primary_goal: :endurance, days_per_week: 4, session_minutes: 60, equipment: :gym, experience_level: :intermediate) }

    it "returns 0.0 (no muscle targets)" do
      expect(subject.compliance_ratio).to eq(0.0)
    end

    it "returns empty breakdown" do
      expect(subject.breakdown).to eq([])
    end
  end
end
