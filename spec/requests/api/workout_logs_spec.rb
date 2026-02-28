require "rails_helper"

RSpec.describe "Api::WorkoutLogs", type: :request do
  let(:user) { create(:user) }
  let(:headers) { { "Authorization" => "Bearer #{user.api_token}" } }

  describe "GET /api/workout_logs" do
    it "returns 401 without auth" do
      get "/api/workout_logs"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns empty array when no workouts" do
      get "/api/workout_logs", headers: headers
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["workouts"]).to eq([])
      expect(body["page"]).to eq(1)
      expect(body["has_more"]).to eq(false)
    end

    it "returns completed workouts with exercise sets" do
      log = create(:workout_log, user: user, status: :completed,
        actual_stress: 42.5, allowed_stress: 100.0,
        started_at: 1.hour.ago, completed_at: Time.current)
      create(:exercise_set_log, workout_log: log,
        exercise_name: "bench press", set_number: 1,
        weight: 135, reps: 5, rpe: 7, stress_units: 12.5)
      create(:exercise_set_log, workout_log: log,
        exercise_name: "bench press", set_number: 2,
        weight: 135, reps: 5, rpe: 8, stress_units: 15.0)

      get "/api/workout_logs", headers: headers
      body = JSON.parse(response.body)

      expect(body["workouts"].length).to eq(1)
      workout = body["workouts"].first
      expect(workout["actual_stress"]).to eq(42.5)
      expect(workout["exercise_sets"].length).to eq(2)
      expect(workout["exercise_sets"].first["exercise_name"]).to eq("bench press")
    end

    it "excludes in-progress workouts" do
      create(:workout_log, user: user, status: :in_progress, started_at: Time.current)
      create(:workout_log, user: user, status: :completed,
        started_at: 1.hour.ago, completed_at: Time.current)

      get "/api/workout_logs", headers: headers
      body = JSON.parse(response.body)

      expect(body["workouts"].length).to eq(1)
      expect(body["workouts"].first["status"]).to eq("completed")
    end

    it "orders by most recent first" do
      old_log = create(:workout_log, user: user, status: :completed,
        started_at: 3.days.ago, completed_at: 3.days.ago + 1.hour)
      new_log = create(:workout_log, user: user, status: :completed,
        started_at: 1.day.ago, completed_at: 1.day.ago + 1.hour)

      get "/api/workout_logs", headers: headers
      body = JSON.parse(response.body)

      expect(body["workouts"].first["id"]).to eq(new_log.id)
      expect(body["workouts"].last["id"]).to eq(old_log.id)
    end

    it "paginates results" do
      21.times do |i|
        create(:workout_log, user: user, status: :completed,
          started_at: (21 - i).days.ago,
          completed_at: (21 - i).days.ago + 1.hour)
      end

      get "/api/workout_logs", headers: headers
      body = JSON.parse(response.body)
      expect(body["workouts"].length).to eq(20)
      expect(body["has_more"]).to eq(true)

      get "/api/workout_logs", headers: headers, params: { page: 2 }
      body = JSON.parse(response.body)
      expect(body["workouts"].length).to eq(1)
      expect(body["has_more"]).to eq(false)
    end

    it "does not return other users workouts" do
      other = create(:user)
      create(:workout_log, user: other, status: :completed,
        started_at: 1.hour.ago, completed_at: Time.current)

      get "/api/workout_logs", headers: headers
      body = JSON.parse(response.body)
      expect(body["workouts"]).to eq([])
    end
  end

  describe "GET /api/workout_logs/:id" do
    it "returns a single workout with sets" do
      log = create(:workout_log, user: user, status: :completed,
        actual_stress: 55.0, allowed_stress: 80.0,
        started_at: 1.hour.ago, completed_at: Time.current)
      create(:exercise_set_log, workout_log: log,
        exercise_name: "squat", set_number: 1,
        weight: 225, reps: 3, rpe: 9, stress_units: 25.0)

      get "/api/workout_logs/#{log.id}", headers: headers
      body = JSON.parse(response.body)

      expect(body["workout"]["id"]).to eq(log.id)
      expect(body["workout"]["exercise_sets"].length).to eq(1)
      expect(body["workout"]["exercise_sets"].first["exercise_name"]).to eq("squat")
    end

    it "returns 404 for other users workout" do
      other = create(:user)
      log = create(:workout_log, user: other, status: :completed,
        started_at: 1.hour.ago, completed_at: Time.current)

      get "/api/workout_logs/#{log.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
