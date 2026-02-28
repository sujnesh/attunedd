require "rails_helper"

RSpec.describe "Api::Auth", type: :request do
  describe "POST /api/auth/register" do
    it "creates a user and returns api_token with has_preferences" do
      post "/api/auth/register",
        params: { email: "new@example.com", password: "Password1", password_confirmation: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body["user"]["email"]).to eq("new@example.com")
      expect(body["api_token"]).to be_present
      expect(body["token_expires_at"]).to be_present
      expect(body["has_preferences"]).to eq(false)
    end

    it "returns 422 for duplicate email" do
      create(:user, email: "taken@example.com")

      post "/api/auth/register",
        params: { email: "taken@example.com", password: "Password1", password_confirmation: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      body = JSON.parse(response.body)
      expect(body["errors"]).to include(a_string_matching(/email/i))
    end

    it "returns 422 for missing password" do
      post "/api/auth/register",
        params: { email: "new@example.com", password: "", password_confirmation: "" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      body = JSON.parse(response.body)
      expect(body["errors"]).to include(a_string_matching(/password/i))
    end

    it "returns 422 for mismatched password confirmation" do
      post "/api/auth/register",
        params: { email: "new@example.com", password: "Password1", password_confirmation: "different" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      body = JSON.parse(response.body)
      expect(body["errors"]).to include(a_string_matching(/confirmation/i))
    end
  end

  describe "POST /api/auth/login" do
    let!(:user) { create(:user, email: "test@example.com", password: "Password1") }

    it "returns api_token and has_preferences on valid credentials" do
      post "/api/auth/login",
        params: { email: "test@example.com", password: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["user"]["email"]).to eq("test@example.com")
      expect(body["api_token"]).to be_present
      expect(body["has_preferences"]).to eq(false)
    end

    it "returns has_preferences true when preferences exist" do
      user.create_workout_preference!(
        training_type: :bodybuilding, primary_goal: :hypertrophy,
        experience_level: :intermediate, days_per_week: 4,
        equipment: :gym, session_minutes: 60
      )

      post "/api/auth/login",
        params: { email: "test@example.com", password: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      body = JSON.parse(response.body)
      expect(body["has_preferences"]).to eq(true)
    end

    it "regenerates token on each login" do
      old_token = user.api_token

      post "/api/auth/login",
        params: { email: "test@example.com", password: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      body = JSON.parse(response.body)
      expect(body["api_token"]).not_to eq(old_token)
    end

    it "returns 401 for wrong password" do
      post "/api/auth/login",
        params: { email: "test@example.com", password: "wrongpassword" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
      body = JSON.parse(response.body)
      expect(body["error"]).to eq("Invalid email or password")
    end

    it "returns 401 for non-existent email" do
      post "/api/auth/login",
        params: { email: "nobody@example.com", password: "Password1" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
      body = JSON.parse(response.body)
      expect(body["error"]).to eq("Invalid email or password")
    end
  end

  describe "DELETE /api/auth/logout" do
    let(:user) { create(:user) }

    it "clears the api_token" do
      delete "/api/auth/logout",
        headers: { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["status"]).to eq("logged_out")
      expect(user.reload.api_token).to be_nil
    end

    it "returns 401 without token" do
      delete "/api/auth/logout",
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "POST /api/auth/refresh" do
    let(:user) { create(:user) }
    let(:headers) { { "Authorization" => "Bearer #{user.api_token}" } }

    it "returns a new token with extended expiry" do
      old_token = user.api_token

      post "/api/auth/refresh", headers: headers
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["api_token"]).to be_present
      expect(body["api_token"]).not_to eq(old_token)
      expect(body["token_expires_at"]).to be_present
    end

    it "returns 401 with expired token" do
      user.update!(token_expires_at: 1.day.ago)

      post "/api/auth/refresh", headers: headers
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 without token" do
      post "/api/auth/refresh"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "POST /api/auth/forgot_password" do
    it "returns success even for unknown email" do
      post "/api/auth/forgot_password",
        params: { email: "nonexistent@example.com" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["status"]).to eq("reset_email_sent")
    end

    it "generates reset token for known email" do
      user = create(:user, email: "test@example.com")

      post "/api/auth/forgot_password",
        params: { email: "test@example.com" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:ok)
      user.reload
      expect(user.reset_password_token).to be_present
    end
  end

  describe "POST /api/auth/reset_password" do
    it "resets password and returns new token" do
      user = create(:user)
      raw_token = user.send(:set_reset_password_token)

      post "/api/auth/reset_password",
        params: { token: raw_token, password: "NewPass1!", password_confirmation: "NewPass1!" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["api_token"]).to be_present
      expect(body["token_expires_at"]).to be_present
    end

    it "returns 422 for invalid reset token" do
      post "/api/auth/reset_password",
        params: { token: "badtoken", password: "NewPass1!", password_confirmation: "NewPass1!" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 422 for weak password" do
      user = create(:user)
      raw_token = user.send(:set_reset_password_token)

      post "/api/auth/reset_password",
        params: { token: raw_token, password: "weak", password_confirmation: "weak" }.to_json,
        headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "token expiry" do
    let(:user) { create(:user) }

    it "returns 401 when token is expired" do
      user.update!(token_expires_at: 1.day.ago)

      get "/api/profile",
        headers: { "Authorization" => "Bearer #{user.api_token}" }

      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)["error"]).to eq("Token expired")
    end

    it "allows access with valid non-expired token" do
      get "/api/profile",
        headers: { "Authorization" => "Bearer #{user.api_token}" }

      expect(response).to have_http_status(:ok)
    end
  end
end
