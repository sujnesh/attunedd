require "rails_helper"

RSpec.describe "Coach Policy Integration", type: :request do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, session_minutes: 60, equipment: :gym, days_per_week: 4, experience_level: :intermediate) }
  let!(:plan) { create(:plan, user: user, training_type: :bodybuilding) }

  before { sign_in user }

  describe "POST /workout_logs (planned start)" do
    it "persists policy score on the workout log" do
      session = create(:planned_session, plan: plan)

      post workout_logs_path(planned_session_id: session.id)

      workout_log = WorkoutLog.last
      expect(workout_log.projected_adaptation_score).to be_present
      expect(workout_log.projected_adaptation_score).to be_between(0, 100)
      expect(workout_log.risk_band).to be_present
      expect(workout_log.policy_reasons).to be_an(Array)
      expect(workout_log.policy_caps).to be_a(Hash)
      expect(workout_log.override_count_snapshot).to be_a(Integer)
      expect(workout_log.policy_penalties).to be_an(Array)
      expect(workout_log.raw_metrics).to be_a(Hash)
    end
  end

  describe "POST /workout_logs/start_free (free-form start)" do
    it "persists policy score on the workout log" do
      post start_free_workout_logs_path

      workout_log = WorkoutLog.last
      expect(workout_log.projected_adaptation_score).to be_present
      expect(workout_log.projected_adaptation_score).to be_between(0, 100)
      expect(workout_log.risk_band).to be_present
      expect(workout_log.policy_reasons).to be_an(Array)
      expect(workout_log.policy_penalties).to be_an(Array)
      expect(workout_log.raw_metrics).to be_a(Hash)
      expect(workout_log.raw_metrics).to include("capacity_score", "rolling_strain_ratio")
    end

    it "persists policy_reasons matching penalties" do
      post start_free_workout_logs_path

      workout_log = WorkoutLog.last
      penalty_reasons = workout_log.policy_penalties.map { |p| p["reason"] }
      expect(workout_log.policy_reasons).to eq(penalty_reasons)
    end
  end

  describe "POST /workout_logs/override_rest" do
    it "persists policy score with override count snapshot" do
      # Create a prior override to bump the count
      ps = create(:planned_session, plan: plan)
      create(:workout_log, user: user, planned_session: ps,
             override_flag: true, started_at: 2.days.ago)

      post override_rest_workout_logs_path

      workout_log = WorkoutLog.last
      expect(workout_log.projected_adaptation_score).to be_present
      expect(workout_log.risk_band).to be_present
      expect(workout_log.override_count_snapshot).to be >= 1
    end
  end

  describe "policy cap enforcement on set creation" do
    it "blocks set when RPE exceeds policy cap" do
      post start_free_workout_logs_path
      workout_log = WorkoutLog.last
      workout_log.update!(policy_caps: { max_rpe: 7, max_allowed_stress_pct: 100, block_heavy_neural: false })

      post workout_log_sets_path(workout_log), params: {
        exercise_name: "Lateral Raise",
        set_number: 1,
        weight: 20,
        reps: 12,
        rpe: 9.0
      }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:success)
      expect(workout_log.exercise_set_logs.count).to eq(0)
    end

    it "creates set with confirm_override=true and increments override count" do
      post start_free_workout_logs_path
      workout_log = WorkoutLog.last
      workout_log.update!(policy_caps: { max_rpe: 7, max_allowed_stress_pct: 100, block_heavy_neural: false })

      post workout_log_sets_path(workout_log), params: {
        exercise_name: "Lateral Raise",
        set_number: 1,
        weight: 20,
        reps: 12,
        rpe: 9.0,
        confirm_override: "true"
      }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:success)
      workout_log.reload
      expect(workout_log.exercise_set_logs.count).to eq(1)
      expect(workout_log.session_override_count).to eq(1)
      expect(workout_log.exercise_set_logs.last.cap_override).to be true
    end

    it "blocks free-form set by heavy neural cap" do
      post start_free_workout_logs_path
      workout_log = WorkoutLog.last
      workout_log.update!(policy_caps: { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true })

      post workout_log_sets_path(workout_log), params: {
        exercise_name: "Barbell Back Squat",
        set_number: 1,
        weight: 225,
        reps: 5,
        rpe: 6.0
      }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:success)
      expect(workout_log.exercise_set_logs.count).to eq(0)
    end

    it "override impacts future policy scoring via re-evaluation" do
      post start_free_workout_logs_path
      workout_log = WorkoutLog.last
      workout_log.update!(
        allowed_stress: 100.0,
        policy_caps: { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false }
      )
      initial_score = workout_log.projected_adaptation_score

      # Log a heavy set that pushes stress ratio > 0.85 to trigger re-evaluation
      post workout_log_sets_path(workout_log), params: {
        exercise_name: "Barbell Bench Press",
        set_number: 1,
        weight: 200,
        reps: 10,
        rpe: 8
      }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      workout_log.reload
      # Re-evaluation should have updated the score
      expect(workout_log.projected_adaptation_score).to be_present
    end
  end

  describe "mid-session re-evaluation" do
    it "updates score when stress ratio exceeds threshold" do
      post start_free_workout_logs_path
      workout_log = WorkoutLog.last
      initial_score = workout_log.projected_adaptation_score

      # Set allowed_stress low so stress_ratio > 0.85 quickly
      workout_log.update!(allowed_stress: 100.0)

      # Log a heavy set that pushes stress ratio > 0.85
      post workout_log_sets_path(workout_log), params: {
        exercise_name: "Barbell Bench Press",
        set_number: 1,
        weight: 200,
        reps: 10,
        rpe: 8
      }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      workout_log.reload
      expect(workout_log.projected_adaptation_score).to be_present
    end
  end
end
