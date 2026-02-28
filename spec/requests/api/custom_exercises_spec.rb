require "rails_helper"

RSpec.describe "Api::CustomExercises", type: :request do
  let(:user) { create(:user) }
  let(:headers) do
    { "Authorization" => "Bearer #{user.api_token}", "Content-Type" => "application/json" }
  end

  it "returns 401 without auth" do
    post "/api/custom_exercises",
      params: { custom_exercise: { name: "Test", primary_muscle: "chest", movement_pattern: "push", equipment_type: "barbell" } }.to_json,
      headers: { "Content-Type" => "application/json" }

    expect(response).to have_http_status(:unauthorized)
  end

  it "creates a custom exercise" do
    post "/api/custom_exercises",
      params: { custom_exercise: { name: "Cable Fly", primary_muscle: "chest", movement_pattern: "horizontal_push", equipment_type: "cable" } }.to_json,
      headers: headers

    expect(response).to have_http_status(:created)
    body = JSON.parse(response.body)
    expect(body["name"]).to eq("Cable Fly")
    expect(body["primary_muscle"]).to eq("chest")
  end

  it "returns errors for invalid exercise" do
    post "/api/custom_exercises",
      params: { custom_exercise: { name: "", primary_muscle: "chest", movement_pattern: "push" } }.to_json,
      headers: headers

    expect(response).to have_http_status(:unprocessable_content)
    body = JSON.parse(response.body)
    expect(body["errors"]).to be_present
  end
end
