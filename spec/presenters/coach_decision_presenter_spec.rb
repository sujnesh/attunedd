require "rails_helper"

RSpec.describe CoachDecisionPresenter do
  let(:user) { create(:user) }
  let!(:prefs) { create(:workout_preference, user: user, training_type: :bodybuilding, primary_goal: :hypertrophy, session_minutes: 60, equipment: :gym, days_per_week: 4, experience_level: :intermediate) }
  let!(:plan) { create(:plan, user: user, training_type: :bodybuilding) }

  after { Rails.cache.clear }

  describe "score, band, and reasons" do
    it "returns correct values from the engine" do
      presenter = described_class.new(user: user)

      expect(presenter.score).to eq(100)
      expect(presenter.band).to eq(:optimal)
      expect(presenter.reasons).to be_empty
      expect(presenter.override_warning).to be false
      expect(presenter.available).to be true
    end
  end

  describe "reasons capped at 3" do
    it "only exposes the first 3 reasons" do
      # Stack enough penalties to generate 4+ reasons
      ps = create(:planned_session, plan: plan)
      wl = create(:workout_log, :completed, user: user, planned_session: ps, completed_at: 1.day.ago)
      create(:exercise_set_log, workout_log: wl, muscle_group: "chest", exercise_name: "Bench Press", set_number: 1)
      create(:exercise_set_log, workout_log: wl, exercise_name: "Barbell Back Squat", muscle_group: "quads", set_number: 1)

      2.times do |i|
        create(:workout_log, user: user, planned_session: ps, override_flag: true, started_at: (i + 1).days.ago)
      end

      presenter = described_class.new(
        user: user,
        intended_muscles: ["chest"],
        capacity_score: 0.70,
        session_has_heavy_neural: true
      )

      expect(presenter.reasons.length).to be <= 3
    end
  end

  describe "band label mapping" do
    it "maps optimal to 'Optimal'" do
      presenter = described_class.new(user: user)
      expect(presenter.band_label).to eq("Optimal")
    end

    it "maps suboptimal to 'Suboptimal'" do
      presenter = described_class.new(user: user, capacity_score: 0.82)
      # capacity 0.82 gives -8, fatigue -8 = 84 → suboptimal
      allow_any_instance_of(CoachPolicyEngine).to receive(:evaluate).and_return(
        CoachPolicyEngine::PolicyResult.new(
          projected_adaptation_score: 78,
          risk_band: :suboptimal,
          reasons: ["Capacity reduced"],
          suggested_caps: { max_rpe: 8, max_allowed_stress_pct: 85, block_heavy_neural: false, max_cardio_zone: 5 },
          override_required: true,
          penalties: [],
          raw_metrics: {}
        )
      )

      presenter = described_class.new(user: user, capacity_score: 0.82)
      expect(presenter.band_label).to eq("Suboptimal")
    end

    it "maps high_risk to 'High Risk'" do
      allow_any_instance_of(CoachPolicyEngine).to receive(:evaluate).and_return(
        CoachPolicyEngine::PolicyResult.new(
          projected_adaptation_score: 55,
          risk_band: :high_risk,
          reasons: ["Very low capacity"],
          suggested_caps: { max_rpe: 7, max_allowed_stress_pct: 60, block_heavy_neural: true, max_cardio_zone: 3 },
          override_required: true,
          penalties: [],
          raw_metrics: {}
        )
      )

      presenter = described_class.new(user: user, capacity_score: 0.50)
      expect(presenter.band_label).to eq("High Risk")
    end
  end

  describe "CSS class methods" do
    it "returns correct score_text_class for optimal" do
      presenter = described_class.new(user: user)
      expect(presenter.score_text_class).to eq("text-teal-300")
    end

    it "returns correct badge_classes for optimal" do
      presenter = described_class.new(user: user)
      expect(presenter.badge_classes).to eq("bg-teal-400/15 text-teal-300 border-teal-400/20")
    end
  end

  describe "caching", :caching do
    around do |example|
      original_store = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      example.run
      Rails.cache = original_store
    end

    it "does not re-evaluate the engine on the second call" do
      engine = instance_double(CoachPolicyEngine)
      expect(CoachPolicyEngine).to receive(:new).with(user).once.and_return(engine)
      expect(engine).to receive(:evaluate).once.and_return(
        CoachPolicyEngine::PolicyResult.new(
          projected_adaptation_score: 100,
          risk_band: :optimal,
          reasons: [],
          suggested_caps: { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false, max_cardio_zone: 5 },
          override_required: false,
          penalties: [],
          raw_metrics: {}
        )
      )

      described_class.new(user: user)
      described_class.new(user: user)
    end

    it "re-evaluates after bust_cache" do
      engine = instance_double(CoachPolicyEngine)
      allow(CoachPolicyEngine).to receive(:new).with(user).and_return(engine)
      expect(engine).to receive(:evaluate).twice.and_return(
        CoachPolicyEngine::PolicyResult.new(
          projected_adaptation_score: 100,
          risk_band: :optimal,
          reasons: [],
          suggested_caps: { max_rpe: 10, max_allowed_stress_pct: 100, block_heavy_neural: false, max_cardio_zone: 5 },
          override_required: false,
          penalties: [],
          raw_metrics: {}
        )
      )

      described_class.new(user: user)
      described_class.bust_cache(user)
      described_class.new(user: user)
    end
  end

  describe "failure handling" do
    it "sets unavailable when engine raises" do
      allow(CoachPolicyEngine).to receive(:new).and_raise(StandardError, "DB gone")

      presenter = described_class.new(user: user)

      expect(presenter.unavailable?).to be true
      expect(presenter.available).to be false
    end

    it "does not propagate the exception" do
      allow(CoachPolicyEngine).to receive(:new).and_raise(StandardError, "DB gone")

      expect { described_class.new(user: user) }.not_to raise_error
    end
  end

  describe "override warning" do
    it "is true when band is not optimal" do
      allow_any_instance_of(CoachPolicyEngine).to receive(:evaluate).and_return(
        CoachPolicyEngine::PolicyResult.new(
          projected_adaptation_score: 78,
          risk_band: :suboptimal,
          reasons: ["Capacity reduced"],
          suggested_caps: { max_rpe: 8, max_allowed_stress_pct: 85, block_heavy_neural: false, max_cardio_zone: 5 },
          override_required: true,
          penalties: [],
          raw_metrics: {}
        )
      )

      presenter = described_class.new(user: user)
      expect(presenter.override_warning).to be true
    end

    it "is false when band is optimal" do
      presenter = described_class.new(user: user)
      expect(presenter.override_warning).to be false
    end
  end
end
