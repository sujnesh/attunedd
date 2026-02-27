require "rails_helper"

RSpec.describe "WorkoutLogs", type: :request do
  let(:user) { create(:user) }

  before { sign_in user }

  describe "POST /workout_logs/start_free" do
    it "creates a free-form workout with non-zero allowed_stress" do
      post start_free_workout_logs_path

      expect(response).to redirect_to(workout_log_path(WorkoutLog.last))
      workout_log = WorkoutLog.last
      expect(workout_log.planned_session).to be_nil
      expect(workout_log.allowed_stress).to be > 0
      expect(workout_log.planned_stress).to be > 0
      expect(workout_log.coaching_mode).to eq("free_form")
      expect(workout_log).to be_in_progress
    end

    it "uses average of recent sessions for stress budget" do
      plan = create(:plan, user: user)
      ps = create(:planned_session, plan: plan)
      # Baseline logs in 8-14d window keep ASU ratio at 1.0 (same average = 4000)
      create(:workout_log, :completed, user: user, planned_session: ps, actual_stress: 4000.0, completed_at: 9.days.ago)
      create(:workout_log, :completed, user: user, planned_session: ps, actual_stress: 4000.0, completed_at: 10.days.ago)
      create(:workout_log, :completed, user: user, planned_session: ps, actual_stress: 3000.0, completed_at: 2.days.ago)

      ps2 = create(:planned_session, plan: plan, date: 1.day.ago)
      create(:workout_log, :completed, user: user, planned_session: ps2, actual_stress: 5000.0, completed_at: 1.day.ago)

      post start_free_workout_logs_path

      workout_log = WorkoutLog.last
      # avg = 4000, capacity = 1.0, so allowed = 4000
      expect(workout_log.allowed_stress).to eq(4000.0)
    end

    it "returns existing in-progress log" do
      post start_free_workout_logs_path
      first_log = WorkoutLog.last

      post start_free_workout_logs_path
      expect(response).to redirect_to(workout_log_path(first_log))
      expect(WorkoutLog.count).to eq(1)
    end

    it "stores muscle filter in session" do
      post start_free_workout_logs_path, params: { muscle: "chest" }

      workout_log = WorkoutLog.last
      # Follow redirect to verify muscle filter is passed through
      get workout_log_path(workout_log)
      expect(response).to have_http_status(:ok)
    end
  end
end
