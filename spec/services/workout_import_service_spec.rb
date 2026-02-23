require "rails_helper"

RSpec.describe WorkoutImportService do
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
      let(:raw_text) { "Monday: Bench Press 4x8 @ 185lbs, Barbell Row 3x10 @ 135lbs" }
      let(:llm_response) do
        {
          "workouts" => [
            {
              "date" => "2026-02-20",
              "exercises" => [
                {
                  "name" => "Barbell Bench Press",
                  "sets" => [
                    { "weight" => 185, "reps" => 8, "rpe" => 7 },
                    { "weight" => 185, "reps" => 8, "rpe" => 7 },
                    { "weight" => 185, "reps" => 8, "rpe" => 8 },
                    { "weight" => 185, "reps" => 7, "rpe" => 8.5 }
                  ]
                },
                {
                  "name" => "Barbell Row",
                  "sets" => [
                    { "weight" => 135, "reps" => 10, "rpe" => 7 },
                    { "weight" => 135, "reps" => 10, "rpe" => 7 },
                    { "weight" => 135, "reps" => 10, "rpe" => 7.5 }
                  ]
                }
              ]
            }
          ]
        }
      end

      before do
        allow(llm_client).to receive(:structured_completion).and_return(llm_response)
      end

      it "creates workout logs with backdated timestamps" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call

        expect(result.error).to be_nil
        expect(result.workout_logs.size).to eq(1)

        log = result.workout_logs.first
        expect(log.status).to eq("completed")
        expect(log.coaching_mode).to eq("imported")
        expect(log.planned_session).to be_nil
        expect(log.started_at.to_date).to eq(Date.parse("2026-02-20"))
      end

      it "creates exercise set logs with muscle_group populated" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call
        log = result.workout_logs.first

        bench_sets = log.exercise_set_logs.where(exercise_name: "Barbell Bench Press")
        expect(bench_sets.count).to eq(4)
        expect(bench_sets.first.muscle_group).to eq("chest")
        expect(bench_sets.first.movement_pattern).to eq("horizontal_push")

        row_sets = log.exercise_set_logs.where(exercise_name: "Barbell Row")
        expect(row_sets.count).to eq(3)
        expect(row_sets.first.muscle_group).to eq("back")
      end

      it "computes actual_stress from set data" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call
        log = result.workout_logs.first

        expect(log.actual_stress).to be > 0
      end

      it "returns no warnings for known exercises" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call
        expect(result.warnings).to be_empty
      end
    end

    context "with unknown exercises" do
      let(:raw_text) { "Monday: Mystery Exercise 3x10 @ 100lbs" }
      let(:llm_response) do
        {
          "workouts" => [
            {
              "date" => "2026-02-20",
              "exercises" => [
                {
                  "name" => "Mystery Exercise",
                  "sets" => [
                    { "weight" => 100, "reps" => 10, "rpe" => 7 }
                  ]
                }
              ]
            }
          ]
        }
      end

      before do
        allow(llm_client).to receive(:structured_completion).and_return(llm_response)
      end

      it "imports with warning and nil muscle_group" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call

        expect(result.warnings).to include(match(/Mystery Exercise/))
        log = result.workout_logs.first
        set_log = log.exercise_set_logs.first
        expect(set_log.muscle_group).to be_nil
      end
    end

    context "when LLM fails" do
      let(:raw_text) { "some gibberish" }

      before do
        allow(llm_client).to receive(:structured_completion).and_raise(LLM::ParseError, "Empty response from LLM")
      end

      it "returns error result with empty workout_logs" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call

        expect(result.workout_logs).to be_empty
        expect(result.error).to include("Could not parse")
      end
    end

    context "with case-insensitive exercise matching" do
      let(:raw_text) { "Monday: barbell bench press 3x8 @ 185lbs" }
      let(:llm_response) do
        {
          "workouts" => [
            {
              "date" => "2026-02-20",
              "exercises" => [
                {
                  "name" => "barbell bench press",
                  "sets" => [{ "weight" => 185, "reps" => 8, "rpe" => 7 }]
                }
              ]
            }
          ]
        }
      end

      before do
        allow(llm_client).to receive(:structured_completion).and_return(llm_response)
      end

      it "matches via fuzzy fallback" do
        result = described_class.new(user, raw_text, llm_client: llm_client).call

        expect(result.warnings).to be_empty
        set_log = result.workout_logs.first.exercise_set_logs.first
        expect(set_log.muscle_group).to eq("chest")
      end
    end
  end
end
