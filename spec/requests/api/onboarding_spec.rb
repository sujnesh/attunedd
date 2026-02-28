require "rails_helper"

RSpec.describe "Api::Onboarding", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  describe "POST /api/onboarding/preferences" do
    let(:valid_params) do
      {
        preferences: {
          training_type: "bodybuilding",
          primary_goal: "hypertrophy",
          experience_level: "intermediate",
          days_per_week: 4,
          equipment: "gym",
          session_minutes: 60
        }
      }
    end

    it "returns 401 without auth" do
      post "/api/onboarding/preferences", params: valid_params.to_json,
        headers: { "Content-Type" => "application/json" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "creates preferences and returns 201" do
      expect {
        post "/api/onboarding/preferences", params: valid_params.to_json, headers: headers
      }.to change(WorkoutPreference, :count).by(1)

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      prefs = body["preferences"]

      expect(prefs["training_type"]).to eq("bodybuilding")
      expect(prefs["primary_goal"]).to eq("hypertrophy")
      expect(prefs["experience_level"]).to eq("intermediate")
      expect(prefs["days_per_week"]).to eq(4)
      expect(prefs["equipment"]).to eq("gym")
      expect(prefs["session_minutes"]).to eq(60)
    end

    it "updates existing preferences and returns 200" do
      create(:workout_preference, user: user,
        training_type: :bodybuilding,
        primary_goal: :hypertrophy,
        experience_level: :intermediate,
        days_per_week: 4,
        equipment: :gym,
        session_minutes: 60)

      updated_params = {
        preferences: {
          training_type: "hybrid",
          primary_goal: "strength",
          experience_level: "advanced",
          days_per_week: 5,
          equipment: "home",
          session_minutes: 90
        }
      }

      expect {
        post "/api/onboarding/preferences", params: updated_params.to_json, headers: headers
      }.not_to change(WorkoutPreference, :count)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)

      expect(body["preferences"]["training_type"]).to eq("hybrid")
      expect(body["preferences"]["days_per_week"]).to eq(5)
    end

    it "returns validation errors for invalid data" do
      invalid_params = {
        preferences: {
          training_type: "bodybuilding",
          primary_goal: "hypertrophy",
          experience_level: "intermediate",
          days_per_week: 10,
          equipment: "gym",
          session_minutes: 60
        }
      }

      post "/api/onboarding/preferences", params: invalid_params.to_json, headers: headers

      expect(response).to have_http_status(:unprocessable_entity)
      body = JSON.parse(response.body)
      expect(body["errors"]).to be_present
    end

    it "returns error when required fields are missing" do
      post "/api/onboarding/preferences",
        params: { preferences: { training_type: "bodybuilding" } }.to_json,
        headers: headers

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
