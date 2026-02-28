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

  describe "GET /api/coaching/projections" do
    it "returns 401 without auth" do
      get "/api/coaching/projections"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns empty projections when user has no active plan" do
      get "/api/coaching/projections", headers: headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)

      expect(body["projections"]).to eq([])
      expect(body["heavy_session_simulation"]).to be_nil
    end

    context "with an active plan" do
      let!(:plan) { create(:plan, user: user) }
      let!(:preference) do
        create(:workout_preference, user: user,
          training_type: :bodybuilding,
          primary_goal: :hypertrophy,
          experience_level: :intermediate,
          days_per_week: 4,
          equipment: :gym,
          session_minutes: 60)
      end

      it "returns populated projections with required fields" do
        get "/api/coaching/projections", headers: headers

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)

        expect(body["projections"]).to be_an(Array)
        expect(body["projections"].length).to eq(2)

        projection = body["projections"].first
        expect(projection).to have_key("date")
        expect(projection).to have_key("session_type")
        expect(projection).to have_key("coaching_mode")
        expect(projection).to have_key("primary_muscles")
        expect(projection).to have_key("rest_reason")
      end

      it "returns heavy simulation when completed workouts exist" do
        # Place workout at 10 days ago (in 14-day window, outside 7-day window)
        # so adding heavy_asu to 7-day total changes the ratio
        session = create(:planned_session, plan: plan, date: 10.days.ago)
        create(:workout_log, :completed,
          user: user,
          planned_session: session,
          actual_stress: 80.0,
          started_at: 10.days.ago,
          completed_at: 10.days.ago + 1.hour)

        get "/api/coaching/projections", headers: headers

        body = JSON.parse(response.body)
        sim = body["heavy_session_simulation"]

        expect(sim).not_to be_nil
        expect(sim).to have_key("current_strain_ratio")
        expect(sim).to have_key("projected_strain_ratio")
        expect(sim).to have_key("heavy_asu")
        expect(sim).to have_key("warning")
        expect(sim["projected_strain_ratio"]).to be >= sim["current_strain_ratio"]
      end

      it "returns null simulation when no completed workouts exist" do
        get "/api/coaching/projections", headers: headers

        body = JSON.parse(response.body)
        expect(body["heavy_session_simulation"]).to be_nil
      end
    end
  end
end
