require "rails_helper"

RSpec.describe "Api::Profile", type: :request do
  let(:user) { create(:user) }
  let(:headers) { { "Authorization" => "Bearer #{user.api_token}" } }

  describe "GET /api/profile" do
    it "returns 401 without auth" do
      get "/api/profile"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns user info with null preferences and plan" do
      get "/api/profile", headers: headers
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["user"]["id"]).to eq(user.id)
      expect(body["user"]["email"]).to eq(user.email)
      expect(body["preferences"]).to be_nil
      expect(body["plan"]).to be_nil
    end

    it "returns preferences when set" do
      create(:workout_preference, user: user,
        training_type: "bodybuilding",
        primary_goal: "hypertrophy",
        experience_level: "intermediate",
        days_per_week: 4,
        equipment: "gym",
        session_minutes: 60)

      get "/api/profile", headers: headers
      body = JSON.parse(response.body)

      expect(body["preferences"]["training_type"]).to eq("bodybuilding")
      expect(body["preferences"]["days_per_week"]).to eq(4)
      expect(body["preferences"]["session_minutes"]).to eq(60)
    end

    it "returns active plan when present" do
      plan = create(:plan, user: user, name: "Hypertrophy Block", active: true)

      get "/api/profile", headers: headers
      body = JSON.parse(response.body)

      expect(body["plan"]["id"]).to eq(plan.id)
      expect(body["plan"]["name"]).to eq("Hypertrophy Block")
      expect(body["plan"]["training_type"]).to eq("bodybuilding")
    end

    it "returns null plan when no active plan" do
      create(:plan, user: user, active: false)

      get "/api/profile", headers: headers
      body = JSON.parse(response.body)

      expect(body["plan"]).to be_nil
    end

    it "returns full profile with preferences and plan" do
      create(:workout_preference, user: user, training_type: "bodybuilding", days_per_week: 3, session_minutes: 60)
      create(:plan, user: user, name: "Strength Phase", active: true)

      get "/api/profile", headers: headers
      body = JSON.parse(response.body)

      expect(body["user"]["email"]).to eq(user.email)
      expect(body["preferences"]["training_type"]).to eq("bodybuilding")
      expect(body["plan"]["name"]).to eq("Strength Phase")
    end
  end
end
