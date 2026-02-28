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
