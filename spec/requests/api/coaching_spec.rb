require "rails_helper"

RSpec.describe "Api::Coaching", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  describe "GET /api/coaching/today" do
    it "returns 401 without auth" do
      get "/api/coaching/today"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns coaching data with adaptation score" do
      get "/api/coaching/today", headers: headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)

      expect(body).to have_key("adaptation_score")
      expect(body).to have_key("risk_band")
      expect(body).to have_key("coaching")
      expect(body).to have_key("penalties")
      expect(body).to have_key("raw_metrics")

      coaching = body["coaching"]
      expect(coaching).to have_key("headline")
      expect(coaching).to have_key("tone")
      expect(coaching).to have_key("primary_factor")
      expect(coaching).to have_key("nudges")
      expect(coaching).to have_key("positive_notes")
      expect(coaching["headline"]).to be_a(String)
      expect(coaching["tone"]).to be_a(String)
    end

    it "returns optimal coaching when user has no recent activity" do
      get "/api/coaching/today", headers: headers

      body = JSON.parse(response.body)
      expect(body["adaptation_score"]).to eq(100)
      expect(body["risk_band"]).to eq("optimal")
      expect(body["coaching"]["tone"]).to eq("encouraging")
    end

    it "reflects penalties when user has recent rest overrides" do
      # Create multiple override workouts in the past 7 days
      3.times do |i|
        create(:workout_log,
          user: user,
          status: :completed,
          override_flag: true,
          started_at: (i + 1).days.ago,
          completed_at: (i + 1).days.ago + 1.hour
        )
      end

      get "/api/coaching/today", headers: headers

      body = JSON.parse(response.body)
      expect(body["adaptation_score"]).to be < 100
      expect(body["penalties"]).not_to be_empty
      expect(body["coaching"]["nudges"]).not_to be_empty
    end
  end
end
