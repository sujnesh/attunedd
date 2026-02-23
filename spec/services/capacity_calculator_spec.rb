require "rails_helper"

RSpec.describe CapacityCalculator do
  describe "#capacity_score" do
    context "with neutral inputs" do
      it "returns 1.0" do
        calc = CapacityCalculator.new(readiness_score: 2.0 / 3.0, recent_load_ratio: 1.0, readiness_trend: 1.0)
        expect(calc.capacity_score).to be_within(0.001).of(1.0)
      end
    end

    context "readiness mapping" do
      it "maps readiness_score 0.0 to capacity 0.6" do
        calc = CapacityCalculator.new(readiness_score: 0.0, recent_load_ratio: 1.0, readiness_trend: 1.0)
        expect(calc.capacity_score).to be_within(0.001).of(0.6)
      end

      it "maps readiness_score 0.5 to capacity 0.9" do
        calc = CapacityCalculator.new(readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.0)
        expect(calc.capacity_score).to be_within(0.001).of(0.9)
      end

      it "maps readiness_score 1.0 to capacity 1.2" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 1.0, readiness_trend: 1.0)
        expect(calc.capacity_score).to be_within(0.001).of(1.2)
      end
    end

    context "load modifier thresholds" do
      it "applies 0.8 modifier when load ratio > 1.3 (overreaching)" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 1.4, readiness_trend: 1.0)
        # 1.2 * 0.8 = 0.96
        expect(calc.capacity_score).to be_within(0.001).of(0.96)
      end

      it "applies 0.9 modifier when load ratio > 1.15" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 1.2, readiness_trend: 1.0)
        # 1.2 * 0.9 = 1.08
        expect(calc.capacity_score).to be_within(0.001).of(1.08)
      end

      it "applies 1.1 modifier when load ratio < 0.7 (under-training)" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 0.6, readiness_trend: 1.0)
        # 1.2 * 1.1 = 1.32, clamped to 1.2
        expect(calc.capacity_score).to eq(1.2)
      end

      it "applies 1.0 modifier when load ratio is normal" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 1.0, readiness_trend: 1.0)
        expect(calc.capacity_score).to be_within(0.001).of(1.2)
      end
    end

    context "readiness trend" do
      it "applies 1.05 multiplier for improving trend" do
        calc = CapacityCalculator.new(readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 1.05)
        # 0.9 * 1.05 = 0.945
        expect(calc.capacity_score).to be_within(0.001).of(0.945)
      end

      it "applies 0.95 multiplier for declining trend" do
        calc = CapacityCalculator.new(readiness_score: 0.5, recent_load_ratio: 1.0, readiness_trend: 0.95)
        # 0.9 * 0.95 = 0.855
        expect(calc.capacity_score).to be_within(0.001).of(0.855)
      end
    end

    context "clamping" do
      it "clamps to minimum 0.6" do
        calc = CapacityCalculator.new(readiness_score: 0.0, recent_load_ratio: 1.4, readiness_trend: 0.95)
        # 0.6 * 0.95 * 0.8 = 0.456, clamped to 0.6
        expect(calc.capacity_score).to eq(0.6)
      end

      it "clamps to maximum 1.2" do
        calc = CapacityCalculator.new(readiness_score: 1.0, recent_load_ratio: 0.5, readiness_trend: 1.05)
        # 1.2 * 1.05 * 1.1 = 1.386, clamped to 1.2
        expect(calc.capacity_score).to eq(1.2)
      end
    end

    context "default arguments" do
      it "returns 1.0 with no arguments" do
        calc = CapacityCalculator.new
        expect(calc.capacity_score).to be_within(0.001).of(1.0)
      end
    end
  end

  describe ".for_user" do
    let(:user) { create(:user) }

    it "returns a CapacityCalculator instance" do
      calc = CapacityCalculator.for_user(user)
      expect(calc).to be_a(CapacityCalculator)
    end

    it "returns 1.0 without WHOOP data" do
      calc = CapacityCalculator.for_user(user)
      expect(calc.capacity_score).to be_within(0.001).of(1.0)
    end
  end
end
