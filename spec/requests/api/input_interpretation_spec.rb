require "rails_helper"

RSpec.describe "Api::InputInterpretation", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  it "returns 401 without auth" do
    post "/api/interpret_input", params: { raw_text: "bench 3x8" }.to_json,
      headers: { "Content-Type" => "application/json" }

    expect(response).to have_http_status(:unauthorized)
  end

  it "interprets raw text input" do
    post "/api/interpret_input", params: { raw_text: "bench 3x8" }.to_json,
      headers: headers

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body).to have_key("status")
    expect(body).to have_key("exercise")
  end

  it "rejects input over 500 characters" do
    post "/api/interpret_input", params: { raw_text: "a" * 501 }.to_json,
      headers: headers

    expect(response).to have_http_status(:unprocessable_content)
  end
end
