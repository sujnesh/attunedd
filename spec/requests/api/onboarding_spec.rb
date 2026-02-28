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

    it "creates preferences, generates plan, and returns 201" do
      expect {
        post "/api/onboarding/preferences", params: valid_params.to_json, headers: headers
      }.to change(WorkoutPreference, :count).by(1)
        .and change(Plan, :count).by(1)

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      prefs = body["preferences"]

      expect(prefs["training_type"]).to eq("bodybuilding")
      expect(prefs["primary_goal"]).to eq("hypertrophy")
      expect(prefs["experience_level"]).to eq("intermediate")
      expect(prefs["days_per_week"]).to eq(4)
      expect(prefs["equipment"]).to eq("gym")
      expect(prefs["session_minutes"]).to eq(60)

      expect(body["plan_generated"]).to be true
      expect(body["plan"]["name"]).to eq("Upper/Lower 4-Day")
      expect(body["plan"]["training_type"]).to eq("bodybuilding")
      expect(body["plan"]["active"]).to be true
    end

    it "regenerates plan on material preference changes" do
      create(:workout_preference, user: user,
        training_type: :bodybuilding,
        primary_goal: :hypertrophy,
        experience_level: :intermediate,
        days_per_week: 4,
        equipment: :gym,
        session_minutes: 60)
      PlanGenerator.new(user).generate!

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
      expect(body["plan_generated"]).to be true
      expect(body["plan"]["name"]).to eq("Hybrid 5-Day")

      # Old plan deactivated, new plan active
      expect(user.plans.where(active: true).count).to eq(1)
      expect(user.plans.count).to eq(2)
    end

    it "does not regenerate plan on non-material changes" do
      create(:workout_preference, user: user,
        training_type: :bodybuilding,
        primary_goal: :hypertrophy,
        experience_level: :intermediate,
        days_per_week: 4,
        equipment: :gym,
        session_minutes: 60)
      original_plan = PlanGenerator.new(user).generate!

      minor_update = {
        preferences: {
          training_type: "bodybuilding",
          primary_goal: "hypertrophy",
          experience_level: "advanced",
          days_per_week: 4,
          equipment: "gym",
          session_minutes: 90
        }
      }

      post "/api/onboarding/preferences", params: minor_update.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)

      expect(body["plan_generated"]).to be false
      expect(body["plan"]).to be_nil
      expect(user.plans.where(active: true).first.id).to eq(original_plan.id)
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
