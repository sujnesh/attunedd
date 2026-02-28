require "rails_helper"

RSpec.describe "Api::Plans", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  describe "GET /api/plans/current" do
    it "returns 401 without auth" do
      get "/api/plans/current"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns null plan when user has no active plan" do
      get "/api/plans/current", headers: headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["plan"]).to be_nil
      expect(body["week"]).to eq([])
    end

    context "with an active plan" do
      let!(:preference) do
        create(:workout_preference, user: user,
          training_type: :bodybuilding,
          primary_goal: :hypertrophy,
          experience_level: :intermediate,
          days_per_week: 4,
          equipment: :gym,
          session_minutes: 60)
      end
      let!(:plan) { PlanGenerator.new(user).generate! }

      it "returns plan metadata and full week" do
        get "/api/plans/current", headers: headers

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)

        # Plan metadata
        expect(body["plan"]["id"]).to eq(plan.id)
        expect(body["plan"]["name"]).to eq("Upper/Lower 4-Day")
        expect(body["plan"]["training_type"]).to eq("bodybuilding")
        expect(body["plan"]["active"]).to be true

        # Week has 7 days
        week = body["week"]
        expect(week.length).to eq(7)

        # Each day has required fields
        day = week.first
        expect(day).to have_key("date")
        expect(day).to have_key("session_id")
        expect(day).to have_key("session_type")
        expect(day).to have_key("rest_day")
        expect(day).to have_key("blocks")
        expect(day).to have_key("workout_status")
        expect(day).to have_key("today")
      end

      it "marks today correctly" do
        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        today_entries = body["week"].select { |d| d["today"] }
        expect(today_entries.length).to eq(1)
        expect(today_entries.first["date"]).to eq(Date.current.iso8601)
      end

      it "returns exercise blocks for training days" do
        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        training_days = body["week"].reject { |d| d["rest_day"] }
        expect(training_days).not_to be_empty

        training_day = training_days.first
        expect(training_day["blocks"]).to be_an(Array)
        expect(training_day["blocks"]).not_to be_empty
        expect(training_day["blocks"].first).to have_key("name")
        expect(training_day["blocks"].first).to have_key("exercises")
      end

      it "returns empty blocks for rest days" do
        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        rest_days = body["week"].select { |d| d["rest_day"] }
        expect(rest_days).not_to be_empty
        rest_days.each { |d| expect(d["blocks"]).to eq([]) }
      end

      it "includes workout status when a session has been completed" do
        # Resolve today's session and create a completed workout log
        session = SessionResolver.new(plan).resolve(Date.current)
        create(:workout_log, :completed, user: user, planned_session: session,
          started_at: 2.hours.ago, completed_at: 1.hour.ago)

        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        today_entry = body["week"].find { |d| d["today"] }
        expect(today_entry["workout_status"]).to eq("completed")
      end

      it "does not create planned session records (read-only)" do
        expect {
          get "/api/plans/current", headers: headers
        }.not_to change(PlannedSession, :count)
      end

      it "returns session_id when a planned session already exists" do
        session = SessionResolver.new(plan).resolve(Date.current)

        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        today_entry = body["week"].find { |d| d["today"] }
        expect(today_entry["session_id"]).to eq(session.id)
      end

      it "returns null session_id for unmaterialized days" do
        get "/api/plans/current", headers: headers

        body = JSON.parse(response.body)
        body["week"].each do |day|
          expect(day["session_id"]).to be_nil
        end
      end
    end
  end
end
