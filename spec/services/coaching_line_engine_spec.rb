require "rails_helper"

RSpec.describe CoachingLineEngine do
  def build(penalties: [], raw_metrics: {}, capacity_score: 1.0, risk_band: :optimal, coaching_mode: "maintain", compliance_breakdown: [])
    defaults = {
      capacity_score: capacity_score,
      rolling_strain_ratio: 1.0,
      recently_trained_muscles: [],
      heavy_neural_48h: false,
      overrides_7d: 0,
      overrides_14d: 0,
      overtrained_muscles: [],
      deficit_muscles: []
    }
    described_class.call(
      penalties: penalties,
      raw_metrics: defaults.merge(raw_metrics),
      capacity_score: capacity_score,
      risk_band: risk_band,
      coaching_mode: coaching_mode,
      compliance_breakdown: compliance_breakdown
    )
  end

  # ------------------------------------------------------------------
  # Optimal branch — no penalties
  # ------------------------------------------------------------------
  describe "optimal branch (no penalties)" do
    it "returns encouraging tone and cleared headline" do
      result = build
      expect(result.headline).to include("fully recovered").or include("cleared").or include("Push hard")
      expect(result.tone).to eq(:encouraging)
      expect(result.primary_factor).to be_nil
      expect(result.nudges).to be_empty
    end

    it "includes push positive note when coaching_mode is push" do
      result = build(coaching_mode: "push")
      expect(result.positive_notes).to include(a_string_matching(/push/i))
    end
  end

  # ------------------------------------------------------------------
  # Minor flags — total points < 10
  # ------------------------------------------------------------------
  describe "minor flags (total < 10 points)" do
    let(:penalties) do
      [{ category: "stimulus_balance", points: 6, reason: "Deficit", metric_key: "deficit_avoidance" }]
    end

    it "uses minor flag headline regardless of dominant category" do
      result = build(penalties: penalties, risk_band: :optimal)
      expect(result.headline).to include("Minor flags")
      expect(result.primary_factor).to eq("minor_flags")
      expect(result.tone).to eq(:encouraging)
    end

    it "still generates nudges for active penalties" do
      result = build(penalties: penalties, raw_metrics: { deficit_muscles: ["hamstrings"] })
      expect(result.nudges).not_to be_empty
    end
  end

  # ------------------------------------------------------------------
  # Dominant: recovery_window
  # ------------------------------------------------------------------
  describe "dominant: recovery_window" do
    let(:penalties) do
      [
        { category: "recovery_window", points: 10, reason: "Chest trained within 48h", metric_key: "recently_trained_muscle" },
        { category: "recovery_window", points: 12, reason: "Heavy compound lift within 48h", metric_key: "heavy_neural_48h" }
      ]
    end

    it "references recovery in headline" do
      result = build(
        penalties: penalties,
        raw_metrics: { recently_trained_muscles: ["chest"], heavy_neural_48h: true },
        risk_band: :suboptimal
      )
      expect(result.headline).to match(/body is still processing|heavy session/i)
      expect(result.primary_factor).to eq("recovery_window")
      expect(result.tone).to eq(:cautionary)
    end

    it "includes muscle-specific nudge" do
      result = build(
        penalties: penalties,
        raw_metrics: { recently_trained_muscles: ["chest"], heavy_neural_48h: true },
        risk_band: :suboptimal
      )
      expect(result.nudges).to include(a_string_matching(/chest/i))
      expect(result.nudges).to include(a_string_matching(/neural/i))
    end
  end

  # ------------------------------------------------------------------
  # Dominant: systemic_fatigue — high_risk
  # ------------------------------------------------------------------
  describe "dominant: systemic_fatigue (high_risk)" do
    let(:penalties) do
      [{ category: "systemic_fatigue", points: 15, reason: "Capacity very low", metric_key: "low_capacity" }]
    end

    it "mentions recovery priority with capacity percentage" do
      result = build(penalties: penalties, capacity_score: 0.65, risk_band: :high_risk)
      expect(result.headline).to include("Recovery is the priority")
      expect(result.headline).to include("65%")
      expect(result.tone).to eq(:protective)
      expect(result.primary_factor).to eq("systemic_fatigue")
    end
  end

  # ------------------------------------------------------------------
  # Dominant: systemic_fatigue — suboptimal
  # ------------------------------------------------------------------
  describe "dominant: systemic_fatigue (suboptimal)" do
    let(:penalties) do
      [
        { category: "systemic_fatigue", points: 8, reason: "Capacity reduced", metric_key: "reduced_capacity" },
        { category: "systemic_fatigue", points: 8, reason: "Fatigue detected", metric_key: "session_fatigue" }
      ]
    end

    it "mentions fatigue and intensity reduction" do
      result = build(penalties: penalties, capacity_score: 0.80, risk_band: :suboptimal)
      expect(result.headline).to include("Fatigue is elevated")
      expect(result.tone).to eq(:cautionary)
    end
  end

  # ------------------------------------------------------------------
  # Dominant: load_management
  # ------------------------------------------------------------------
  describe "dominant: load_management" do
    let(:penalties) do
      [{ category: "load_management", points: 15, reason: "Stress ratio high", metric_key: "stress_ratio_high" }]
    end

    it "mentions training load and baseline ratio" do
      result = build(
        penalties: penalties,
        raw_metrics: { rolling_strain_ratio: 1.32 },
        risk_band: :suboptimal
      )
      expect(result.headline).to include("training load").and include("1.32x")
      expect(result.primary_factor).to eq("load_management")
    end
  end

  # ------------------------------------------------------------------
  # Dominant: stimulus_balance
  # ------------------------------------------------------------------
  describe "dominant: stimulus_balance" do
    let(:penalties) do
      [
        { category: "stimulus_balance", points: 8, reason: "Overworked", metric_key: "overtrained_muscle" },
        { category: "stimulus_balance", points: 6, reason: "Deficit", metric_key: "deficit_avoidance" }
      ]
    end

    it "mentions rebalancing" do
      result = build(
        penalties: penalties,
        raw_metrics: { overtrained_muscles: ["quads"], deficit_muscles: ["hamstrings"] },
        risk_band: :suboptimal
      )
      expect(result.headline).to include("overworked").or include("Rebalance")
      expect(result.primary_factor).to eq("stimulus_balance")
    end
  end

  # ------------------------------------------------------------------
  # Dominant: override_behavior
  # ------------------------------------------------------------------
  describe "dominant: override_behavior" do
    let(:penalties) do
      [{ category: "override_behavior", points: 10, reason: "3 overrides in 14d", metric_key: "overrides_14d" }]
    end

    it "mentions override count" do
      result = build(
        penalties: penalties,
        raw_metrics: { overrides_14d: 3, overrides_7d: 2 },
        risk_band: :suboptimal
      )
      expect(result.headline).to include("overridden rest").and include("3 times")
      expect(result.primary_factor).to eq("override_behavior")
    end
  end

  # ------------------------------------------------------------------
  # Tie-breaking: fixed priority order
  # ------------------------------------------------------------------
  describe "tie-breaking by priority order" do
    it "recovery_window wins over systemic_fatigue when tied" do
      penalties = [
        { category: "recovery_window", points: 10, reason: "Muscle overlap", metric_key: "recently_trained_muscle" },
        { category: "systemic_fatigue", points: 10, reason: "Capacity reduced", metric_key: "reduced_capacity" }
      ]
      result = build(penalties: penalties, raw_metrics: { recently_trained_muscles: ["chest"] }, risk_band: :suboptimal)
      expect(result.primary_factor).to eq("recovery_window")
    end

    it "systemic_fatigue wins over load_management when tied" do
      penalties = [
        { category: "systemic_fatigue", points: 15, reason: "Low capacity", metric_key: "low_capacity" },
        { category: "load_management", points: 15, reason: "Stress high", metric_key: "stress_ratio_high" }
      ]
      result = build(penalties: penalties, capacity_score: 0.65, risk_band: :high_risk)
      expect(result.primary_factor).to eq("systemic_fatigue")
    end

    it "load_management wins over stimulus_balance when tied" do
      penalties = [
        { category: "load_management", points: 8, reason: "Elevated", metric_key: "stress_ratio_elevated" },
        { category: "stimulus_balance", points: 8, reason: "Overtrained", metric_key: "overtrained_muscle" }
      ]
      result = build(
        penalties: penalties,
        raw_metrics: { rolling_strain_ratio: 1.18, overtrained_muscles: ["quads"] },
        risk_band: :suboptimal
      )
      expect(result.primary_factor).to eq("load_management")
    end
  end

  # ------------------------------------------------------------------
  # Tone mapping
  # ------------------------------------------------------------------
  describe "tone mapping" do
    it "maps optimal → encouraging" do
      result = build(risk_band: :optimal)
      expect(result.tone).to eq(:encouraging)
    end

    it "maps suboptimal → cautionary" do
      penalties = [{ category: "load_management", points: 15, reason: "High", metric_key: "stress_ratio_high" }]
      result = build(penalties: penalties, risk_band: :suboptimal)
      expect(result.tone).to eq(:cautionary)
    end

    it "maps high_risk → protective" do
      penalties = [{ category: "systemic_fatigue", points: 15, reason: "Low", metric_key: "low_capacity" }]
      result = build(penalties: penalties, capacity_score: 0.65, risk_band: :high_risk)
      expect(result.tone).to eq(:protective)
    end
  end

  # ------------------------------------------------------------------
  # Positive notes
  # ------------------------------------------------------------------
  describe "positive notes" do
    it "includes on-track muscle from compliance breakdown" do
      compliance = [{ muscle: "chest", target: 12, actual: 10, ratio: 0.83 }]
      result = build(compliance_breakdown: compliance)
      expect(result.positive_notes).to include(a_string_matching(/chest/i))
    end

    it "does not include overtrained muscles as positive" do
      compliance = [{ muscle: "quads", target: 12, actual: 20, ratio: 1.67 }]
      result = build(compliance_breakdown: compliance)
      expect(result.positive_notes).not_to include(a_string_matching(/quads/i))
    end

    it "notes strong recovery despite flags" do
      penalties = [{ category: "recovery_window", points: 10, reason: "Overlap", metric_key: "recently_trained_muscle" }]
      result = build(
        penalties: penalties,
        capacity_score: 1.1,
        raw_metrics: { recently_trained_muscles: ["chest"] },
        risk_band: :suboptimal
      )
      expect(result.positive_notes).to include(a_string_matching(/recovery is strong/i))
    end
  end

  # ------------------------------------------------------------------
  # All categories active simultaneously
  # ------------------------------------------------------------------
  describe "all categories active" do
    let(:penalties) do
      [
        { category: "recovery_window", points: 12, reason: "Heavy neural", metric_key: "heavy_neural_48h" },
        { category: "systemic_fatigue", points: 15, reason: "Low capacity", metric_key: "low_capacity" },
        { category: "load_management", points: 15, reason: "Stress high", metric_key: "stress_ratio_high" },
        { category: "stimulus_balance", points: 8, reason: "Overtrained", metric_key: "overtrained_muscle" },
        { category: "override_behavior", points: 10, reason: "Overrides", metric_key: "overrides_14d" }
      ]
    end

    it "selects dominant by highest points with tie-break" do
      # systemic_fatigue and load_management both at 15 — systemic wins by priority
      result = build(
        penalties: penalties,
        capacity_score: 0.65,
        raw_metrics: {
          recently_trained_muscles: ["chest"],
          heavy_neural_48h: true,
          rolling_strain_ratio: 1.30,
          overtrained_muscles: ["quads"],
          overrides_14d: 3
        },
        risk_band: :high_risk
      )
      expect(result.primary_factor).to eq("systemic_fatigue")
      expect(result.nudges.size).to eq(5)
      expect(result.tone).to eq(:protective)
    end
  end

  # ------------------------------------------------------------------
  # Edge: string keys instead of symbols
  # ------------------------------------------------------------------
  describe "accepts string keys" do
    it "handles string-keyed penalty hashes" do
      penalties = [{ "category" => "load_management", "points" => 15, "reason" => "High", "metric_key" => "stress_ratio_high" }]
      raw = { "rolling_strain_ratio" => 1.3, "capacity_score" => 0.9 }
      result = described_class.call(
        penalties: penalties,
        raw_metrics: raw,
        capacity_score: 0.9,
        risk_band: :suboptimal,
        coaching_mode: "maintain"
      )
      expect(result.primary_factor).to eq("load_management")
      expect(result.headline).to include("training load")
    end
  end

  # ------------------------------------------------------------------
  # Edge: boundary at exactly 10 points
  # ------------------------------------------------------------------
  describe "boundary: exactly 10 total points" do
    it "10 points triggers dominant category, not minor flags" do
      penalties = [{ category: "recovery_window", points: 10, reason: "Overlap", metric_key: "recently_trained_muscle" }]
      result = build(penalties: penalties, raw_metrics: { recently_trained_muscles: ["chest"] }, risk_band: :suboptimal)
      expect(result.primary_factor).to eq("recovery_window")
      expect(result.headline).not_to include("Minor flags")
    end

    it "9 points triggers minor flags" do
      # Artificially set 9 points to test boundary
      penalties = [{ category: "override_behavior", points: 9, reason: "Custom", metric_key: "overrides_7d" }]
      result = build(penalties: penalties, risk_band: :optimal)
      expect(result.primary_factor).to eq("minor_flags")
      expect(result.headline).to include("Minor flags")
    end
  end

  # ------------------------------------------------------------------
  # Result structure
  # ------------------------------------------------------------------
  describe "result structure" do
    it "returns a Result with all required fields" do
      result = build
      expect(result).to respond_to(:headline, :tone, :primary_factor, :nudges, :positive_notes)
      expect(result.headline).to be_a(String)
      expect(result.tone).to be_a(Symbol)
      expect(result.nudges).to be_an(Array)
      expect(result.positive_notes).to be_an(Array)
    end
  end
end
