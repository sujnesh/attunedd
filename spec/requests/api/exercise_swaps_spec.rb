require "rails_helper"

RSpec.describe "Api::ExerciseSwaps", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  it "returns 401 without auth" do
    get "/api/exercise_swaps", params: { exercise_name: "Bench Press" },
      headers: { "Content-Type" => "application/json" }

    expect(response).to have_http_status(:unauthorized)
  end

  it "returns swap suggestions for a known exercise" do
    get "/api/exercise_swaps", params: { exercise_name: "Bench Press" },
      headers: headers

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body).to be_an(Array)
  end

  it "returns empty array for unknown exercise" do
    get "/api/exercise_swaps", params: { exercise_name: "Nonexistent Exercise XYZ" },
      headers: headers

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body).to eq([])
  end
end
