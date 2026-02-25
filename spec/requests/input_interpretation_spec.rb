require "rails_helper"

RSpec.describe "InputInterpretation", type: :request do
  let(:user) { create(:user) }

  before { sign_in user }

  describe "POST /interpret_input" do
    it "returns high_confidence for valid input" do
      post interpret_input_path, params: { raw_text: "bench 80x8,8,6" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["status"]).to eq("high_confidence")
      expect(json["preview"]).to include("Barbell Bench Press")
      expect(json["confidence"]).to be >= 0.85
    end

    it "returns medium or low confidence for ambiguous input" do
      post interpret_input_path, params: { raw_text: "bench 80" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["status"]).to be_in(["medium_confidence", "low_confidence"])
    end

    it "returns empty status for empty input" do
      post interpret_input_path, params: { raw_text: "" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["status"]).to eq("empty")
    end

    it "returns unrecognized for gibberish" do
      post interpret_input_path, params: { raw_text: "asdfgh jklmno" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["status"]).to eq("unrecognized")
    end

    it "rejects input over 500 characters" do
      post interpret_input_path, params: { raw_text: "a" * 501 }

      expect(response).to have_http_status(:unprocessable_entity)
      json = JSON.parse(response.body)
      expect(json["error"]).to match(/too long/)
    end

    it "redirects unauthenticated users to sign in" do
      sign_out user
      post interpret_input_path, params: { raw_text: "bench 80x8" }

      expect(response).to redirect_to(new_user_session_path)
    end

    it "resolves aliases to canonical exercise names" do
      post interpret_input_path, params: { raw_text: "squat 140x5" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["exercise"]).to eq("Barbell Back Squat")
    end
  end
end
