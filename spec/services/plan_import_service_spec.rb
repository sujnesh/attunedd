require "rails_helper"

RSpec.describe PlanImportService do
  let(:user) { create(:user) }
  let!(:preference) do
    create(:workout_preference,
      user: user,
      training_type: :bodybuilding,
      primary_goal: :hypertrophy,
      days_per_week: 4,
      session_minutes: 60,
      experience_level: :intermediate,
      equipment: :gym
    )
  end

  let(:llm_client) { instance_double("LLM::Client") }

  describe "#call" do
    context "with valid LLM response" do
      let(:raw_text) { "I run a PPL split 5 days a week with extra chest and back work" }
      let(:llm_response) do
        {
          "frequency_per_week" => 5,
          "movement_bias" => {
            "chest" => 1.3,
            "back" => 1.2,
            "side_delts" => 0.8
          },
          "notes" => "Push/Pull/Legs with emphasis on chest and back volume"
        }
      end

      before do
        allow(llm_client).to receive(:structured_completion).and_return(llm_response)
      end

      it "updates days_per_week when different from preference" do
        described_class.new(user, raw_text, llm_client: llm_client).call
        expect(user.reload.workout_preference.days_per_week).to eq(5)
      end

      it "generates a plan" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call
        expect(user.reload.active_plan).to be_present
        expect(result.error).to be_nil
      end

      it "sets custom_weekly_targets with bias adjustments" do
        described_class.new(user, raw_text, llm_client: llm_client).call
        plan = user.reload.active_plan

        expect(plan.custom_weekly_targets).to be_present
        # Base chest=12 * 1.3 = 15.6 → 16
        expect(plan.custom_weekly_targets["chest"]).to eq(16)
        # Base back=14 * 1.2 = 16.8 → 17
        expect(plan.custom_weekly_targets["back"]).to eq(17)
        # Base side_delts=10 * 0.8 = 8
        expect(plan.custom_weekly_targets["side_delts"]).to eq(8)
      end

      it "returns adjustments describing changes" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call

        expect(result.adjustments).to include(match(/frequency/i))
        expect(result.adjustments).to include(match(/bias/i))
      end
    end

    context "when frequency matches preference" do
      let(:raw_text) { "I train 4 days a week, upper/lower split" }
      let(:llm_response) do
        {
          "frequency_per_week" => 4,
          "movement_bias" => {},
          "notes" => "Standard upper/lower split"
        }
      end

      before do
        allow(llm_client).to receive(:structured_completion).and_return(llm_response)
      end

      it "does not update days_per_week" do
        described_class.new(user, raw_text, llm_client: llm_client).call
        expect(user.reload.workout_preference.days_per_week).to eq(4)
      end

      it "does not set custom_weekly_targets when no bias" do
        described_class.new(user, raw_text, llm_client: llm_client).call
        plan = user.reload.active_plan
        expect(plan.custom_weekly_targets).to be_nil
      end
    end

    context "when LLM fails" do
      let(:raw_text) { "some gibberish" }

      before do
        allow(llm_client).to receive(:structured_completion).and_raise(LLM::ParseError, "Invalid JSON from LLM")
      end

      it "returns error result" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call
        expect(result.error).to include("Could not parse")
        expect(result.adjustments).to be_empty
      end
    end
  end
end
