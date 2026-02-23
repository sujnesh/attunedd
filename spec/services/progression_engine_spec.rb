require "rails_helper"

RSpec.describe ProgressionEngine do
  let(:user) { create(:user) }
  let(:plan) { create(:plan, user: user) }

  subject { ProgressionEngine.new(user) }

  describe "#analyze" do
    context "with no plan" do
      let(:user) { create(:user) }

      before { plan.update!(active: false) }

      it "returns hold" do
        result = subject.analyze
        expect(result[:type]).to eq(:hold)
      end
    end

    context "with insufficient data" do
      before { plan } # ensure plan exists

      it "returns hold when less than 3 weeks of completed workouts" do
        result = subject.analyze
        expect(result[:type]).to eq(:hold)
        expect(result[:reason]).to include("Insufficient data")
      end
    end

    context "with 3+ weeks of data" do
      before do
        # Create 4 weeks of completed workouts with rising e1RM
        4.times do |week|
          session = create(:planned_session, plan: plan, date: (week * 7).days.ago)
          wl = create(:workout_log, :completed,
            user: user,
            planned_session: session,
            completed_at: (week * 7).days.ago
          )

          # Progressive overload: weight increases each week
          base_weight = 135 + (3 - week) * 5  # newer weeks = heavier
          create(:exercise_set_log, workout_log: wl, exercise_name: "Bench Press", weight: base_weight, reps: 8, rpe: 7.0, set_number: 1)
          create(:exercise_set_log, workout_log: wl, exercise_name: "Barbell Row", weight: base_weight, reps: 8, rpe: 7.0, set_number: 1)
        end
      end

      it "detects rising strength with stable fatigue" do
        result = subject.analyze
        expect(result[:type]).to eq(:volume_increase)
      end
    end

    context "with declining strength" do
      before do
        4.times do |week|
          session = create(:planned_session, plan: plan, date: (week * 7).days.ago)
          wl = create(:workout_log, :completed,
            user: user,
            planned_session: session,
            completed_at: (week * 7).days.ago
          )

          # Declining weights: newer weeks = lighter (decline)
          base_weight = 135 - (3 - week) * 10
          create(:exercise_set_log, workout_log: wl, exercise_name: "Bench Press", weight: base_weight, reps: 8, rpe: 8.0, set_number: 1)
          create(:exercise_set_log, workout_log: wl, exercise_name: "Barbell Row", weight: base_weight, reps: 8, rpe: 8.0, set_number: 1)
          create(:exercise_set_log, workout_log: wl, exercise_name: "Squat", weight: base_weight, reps: 6, rpe: 8.0, set_number: 1)
        end
      end

      it "recommends deload" do
        result = subject.analyze
        expect(result[:type]).to eq(:deload)
      end
    end
  end

  describe "#run!" do
    before do
      # Ensure enough data for analysis
      4.times do |week|
        session = create(:planned_session, plan: plan, date: (week * 7).days.ago)
        wl = create(:workout_log, :completed,
          user: user,
          planned_session: session,
          completed_at: (week * 7).days.ago
        )
        base_weight = 135 + (3 - week) * 5
        create(:exercise_set_log, workout_log: wl, exercise_name: "Bench Press", weight: base_weight, reps: 8, rpe: 7.0, set_number: 1)
        create(:exercise_set_log, workout_log: wl, exercise_name: "Barbell Row", weight: base_weight, reps: 8, rpe: 7.0, set_number: 1)
      end
    end

    it "creates a plan_adjustment record" do
      expect { subject.run! }.to change { plan.plan_adjustments.count }.by(1)
    end

    it "stores previous_plan_json for rollback" do
      subject.run!
      adjustment = plan.plan_adjustments.last

      expect(adjustment.previous_plan_json).to be_present
    end

    it "does not double-apply for same week" do
      subject.run!
      expect { subject.run! }.not_to change { plan.plan_adjustments.count }
    end
  end
end
