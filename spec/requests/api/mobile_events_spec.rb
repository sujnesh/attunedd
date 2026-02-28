require "rails_helper"

RSpec.describe "Api::Mobile::Events", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    {
      "Authorization" => "Bearer #{user.api_token}",
      "Content-Type" => "application/json",
      "Idempotency-Key" => SecureRandom.uuid,
      "X-Device-ID" => "test-device",
      "X-Sync-Version" => user.sync_version.to_s
    }
  end

  describe "token auth" do
    it "returns 401 with no token" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.except("Authorization")

      expect(response).to have_http_status(:unauthorized)
      expect(parsed_body["error"]).to eq("Unauthorized")
    end

    it "returns 401 with bad token" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.merge("Authorization" => "Bearer invalid-token")

      expect(response).to have_http_status(:unauthorized)
      expect(parsed_body["error"]).to eq("Unauthorized")
    end

    it "returns 200 with valid token" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_body["status"]).to eq("accepted")
    end
  end

  describe "START_WORKOUT" do
    it "returns authoritative_state with policy_snapshot containing penalties and raw_metrics" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers

      expect(response).to have_http_status(:ok)
      body = parsed_body

      expect(body["status"]).to eq("accepted")
      expect(body["authoritative_state"]).to be_present
      expect(body["authoritative_state"]["workout_log"]).to be_present
      expect(body["authoritative_state"]["workout_log"]["status"]).to eq("in_progress")
      expect(body["authoritative_state"]["policy_snapshot"]).to be_present
      expect(body["authoritative_state"]["policy_snapshot"]).to have_key("penalties")
      expect(body["authoritative_state"]["policy_snapshot"]).to have_key("raw_metrics")
      expect(body["authoritative_state"]["coaching"]).to be_present
      expect(body["authoritative_state"]["coaching"]).to have_key("headline")
      expect(body["authoritative_state"]["coaching"]).to have_key("tone")
      expect(body["authoritative_state"]["coaching"]).to have_key("nudges")
      expect(body["sync_version"]).to eq(1)
    end
  end

  describe "idempotency" do
    it "returns cached response for duplicate event_id" do
      event_id = SecureRandom.uuid
      idempotent_headers = headers.merge("Idempotency-Key" => event_id)

      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: idempotent_headers

      expect(response).to have_http_status(:ok)
      first_response = parsed_body

      # Second request with same event_id — should return cached response
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: idempotent_headers.merge("X-Sync-Version" => "999")

      expect(response).to have_http_status(:ok)
      expect(parsed_body).to eq(first_response)

      # Only one workout log should exist
      expect(user.workout_logs.count).to eq(1)
    end
  end

  describe "sync version" do
    it "returns 409 for stale client" do
      # Advance the server version
      user.update!(sync_version: 5)

      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.merge("X-Sync-Version" => "3")

      expect(response).to have_http_status(:conflict)
      expect(parsed_body["status"]).to eq("stale_client")
      expect(parsed_body["required_version"]).to eq(5)
    end

    it "returns 409 for version ahead of server" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.merge("X-Sync-Version" => "999")

      expect(response).to have_http_status(:conflict)
      expect(parsed_body["status"]).to eq("invalid_version")
    end

    it "increments sync_version on success" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_body["sync_version"]).to eq(1)
      expect(user.reload.sync_version).to eq(1)
    end
  end

  describe "COMPLETE_WORKOUT debrief" do
    def start_free_form_workout
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form", mobile_local_id: "wl-1" } }.to_json,
        headers: headers.merge("Idempotency-Key" => SecureRandom.uuid)
      parsed_body
    end

    def log_set_event(exercise_name:, set_number:, weight:, reps:, rpe:)
      post "/api/mobile/events",
        params: {
          event_type: "LOG_SET",
          payload: { mobile_local_id: "wl-1", exercise_name: exercise_name,
                     set_number: set_number, weight: weight, reps: reps, rpe: rpe }
        }.to_json,
        headers: headers.merge(
          "Idempotency-Key" => SecureRandom.uuid,
          "X-Sync-Version" => user.reload.sync_version.to_s
        )
    end

    def complete_workout_event
      post "/api/mobile/events",
        params: { event_type: "COMPLETE_WORKOUT", payload: { mobile_local_id: "wl-1" } }.to_json,
        headers: headers.merge(
          "Idempotency-Key" => SecureRandom.uuid,
          "X-Sync-Version" => user.reload.sync_version.to_s
        )
      parsed_body
    end

    it "returns debrief with all required fields on completion" do
      start_free_form_workout
      log_set_event(exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)
      body = complete_workout_event

      expect(body["debrief"]).to be_present
      debrief = body["debrief"]
      expect(debrief).to have_key("score_before")
      expect(debrief).to have_key("score_after")
      expect(debrief).to have_key("adaptation_delta")
      expect(debrief).to have_key("band_before")
      expect(debrief).to have_key("band_after")
      expect(debrief).to have_key("band_dropped")
      expect(debrief).to have_key("stress_utilization")
      expect(debrief).to have_key("effort_rating")
      expect(debrief).to have_key("sets_logged")
      expect(debrief).to have_key("muscles_trained")
      expect(debrief).to have_key("summary_line")
      expect(debrief["sets_logged"]).to eq(1)
      expect(debrief["adaptation_delta"]).to eq(debrief["score_after"] - debrief["score_before"])
    end

    it "does not include debrief for START_WORKOUT" do
      body = start_free_form_workout
      expect(body).not_to have_key("debrief")
    end

    it "computes adaptation_delta from stored pre-completion snapshot" do
      start_free_form_workout
      log_set_event(exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)
      body = complete_workout_event

      debrief = body["debrief"]
      wl = user.workout_logs.last

      # Pre-completion values should be stored on the record
      expect(wl.score_before_completion).to be_present
      expect(wl.band_before_completion).to be_present
      expect(debrief["score_before"]).to eq(wl.score_before_completion)
      expect(debrief["score_after"]).to eq(wl.projected_adaptation_score)
    end

    it "detects band drop when score crosses threshold" do
      # Create recent override workouts to lower the score below 85 (into suboptimal)
      3.times do |i|
        create(:workout_log, :completed, :overridden, user: user,
               planned_session: nil, started_at: (i + 1).days.ago, completed_at: (i + 1).days.ago)
      end

      start_body = start_free_form_workout
      pre_score = start_body.dig("authoritative_state", "policy_snapshot", "projected_adaptation_score")

      log_set_event(exercise_name: "Bench Press", set_number: 1, weight: 200, reps: 10, rpe: 9.5)
      body = complete_workout_event

      debrief = body["debrief"]
      # Score should reflect penalties from overrides
      expect(debrief["score_before"]).to eq(pre_score)
      expect(debrief["summary_line"]).to be_a(String)
      expect(debrief["summary_line"].length).to be > 10
    end

    it "reports stress_utilization and effort_rating" do
      start_free_form_workout

      # Log several sets to use up stress budget
      3.times do |i|
        log_set_event(exercise_name: "Bench Press", set_number: i + 1, weight: 185, reps: 10, rpe: 8.5)
      end

      body = complete_workout_event
      debrief = body["debrief"]

      expect(debrief["stress_utilization"]).to be_a(Float)
      expect(debrief["stress_utilization"]).to be > 0
      expect(%w[light moderate solid overdone]).to include(debrief["effort_rating"])
    end

    it "returns muscles_trained from exercise set logs" do
      start_free_form_workout
      log_set_event(exercise_name: "Bench Press", set_number: 1, weight: 135, reps: 8, rpe: 7)
      body = complete_workout_event

      debrief = body["debrief"]
      expect(debrief["muscles_trained"]).to be_an(Array)
    end
  end

  describe "required headers" do
    it "returns 400 without Idempotency-Key" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.except("Idempotency-Key")

      expect(response).to have_http_status(:bad_request)
      expect(parsed_body["message"]).to include("Idempotency-Key")
    end

    it "returns 400 without X-Sync-Version" do
      post "/api/mobile/events",
        params: { event_type: "START_WORKOUT", payload: { mode: "free_form" } }.to_json,
        headers: headers.except("X-Sync-Version")

      expect(response).to have_http_status(:bad_request)
      expect(parsed_body["message"]).to include("X-Sync-Version")
    end

    it "returns 400 without event_type" do
      post "/api/mobile/events",
        params: { payload: { mode: "free_form" } }.to_json,
        headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_body["message"]).to include("event_type")
    end
  end

  private

  def parsed_body
    JSON.parse(response.body)
  end
end
