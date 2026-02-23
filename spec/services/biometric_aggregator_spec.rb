require "rails_helper"

RSpec.describe BiometricAggregator do
  let(:user) { create(:user) }

  describe "#biometrics" do
    context "without WHOOP connection" do
      it "returns neutral defaults" do
        result = BiometricAggregator.new(user).biometrics

        expect(result[:readiness_score]).to be_within(0.001).of(2.0 / 3.0)
        expect(result[:recent_load_ratio]).to eq(1.0)
        expect(result[:readiness_trend]).to eq(1.0)
      end
    end

    context "with WHOOP connection but no cycles" do
      before { create(:whoop_connection, user: user) }

      it "returns neutral defaults" do
        result = BiometricAggregator.new(user).biometrics

        expect(result[:readiness_score]).to be_within(0.001).of(2.0 / 3.0)
        expect(result[:recent_load_ratio]).to eq(1.0)
        expect(result[:readiness_trend]).to eq(1.0)
      end
    end

    context "with WHOOP data" do
      before { create(:whoop_connection, user: user) }

      it "returns readiness_score between 0.0 and 1.0" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 75, hrv_rmssd_ms: 45, resting_hr: 58, strain: 12)
        create(:whoop_sleep, user: user, start_at: 1.day.ago, sleep_performance_pct: 85)

        result = BiometricAggregator.new(user).biometrics

        expect(result[:readiness_score]).to be >= 0.0
        expect(result[:readiness_score]).to be <= 1.0
      end

      it "returns higher readiness for good recovery" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 95, hrv_rmssd_ms: 80, resting_hr: 50, strain: 8)
        create(:whoop_sleep, user: user, start_at: 1.day.ago, sleep_performance_pct: 98)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_score]).to be > 0.5
      end

      it "returns lower readiness for poor recovery" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 20, hrv_rmssd_ms: 20, resting_hr: 72, strain: 18)
        create(:whoop_sleep, user: user, start_at: 1.day.ago, sleep_performance_pct: 40)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_score]).to be < 0.5
      end
    end

    context "load ratio" do
      before { create(:whoop_connection, user: user) }

      it "computes load ratio from strain data" do
        # 7-day strain: avg 15
        3.times { |i| create(:whoop_cycle, user: user, start_at: (i + 1).days.ago, recovery_score: 70, strain: 15) }
        # Older 7-day strain: avg 10
        3.times { |i| create(:whoop_cycle, user: user, start_at: (i + 8).days.ago, recovery_score: 70, strain: 10) }

        result = BiometricAggregator.new(user).biometrics
        expect(result[:recent_load_ratio]).to be > 1.0
      end

      it "returns 1.0 without strain data" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 70, strain: nil)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:recent_load_ratio]).to eq(1.0)
      end
    end

    context "readiness trend" do
      before { create(:whoop_connection, user: user) }

      it "returns 1.05 when recovery is improving" do
        # Recent 3 days: high recovery
        3.times { |i| create(:whoop_cycle, user: user, start_at: i.days.ago, recovery_score: 90, strain: 10) }
        # Days 4-6: low recovery
        3.times { |i| create(:whoop_cycle, user: user, start_at: (i + 3).days.ago, recovery_score: 50, strain: 10) }

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_trend]).to eq(1.05)
      end

      it "returns 0.95 when recovery is declining" do
        # Recent 3 days: low recovery
        3.times { |i| create(:whoop_cycle, user: user, start_at: i.days.ago, recovery_score: 50, strain: 10) }
        # Days 4-6: high recovery
        3.times { |i| create(:whoop_cycle, user: user, start_at: (i + 3).days.ago, recovery_score: 90, strain: 10) }

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_trend]).to eq(0.95)
      end

      it "returns 1.0 when recovery is stable" do
        # Similar recovery across all days
        6.times { |i| create(:whoop_cycle, user: user, start_at: i.days.ago, recovery_score: 70, strain: 10) }

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_trend]).to eq(1.0)
      end

      it "returns 1.0 with insufficient trend data" do
        # Only recent data, no previous bucket
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 80, strain: 10)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_trend]).to eq(1.0)
      end
    end

    context "partial data" do
      before { create(:whoop_connection, user: user) }

      it "handles missing sleep data gracefully" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 75, hrv_rmssd_ms: 45, resting_hr: 58, strain: 12)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:readiness_score]).to be_between(0.0, 1.0)
      end

      it "handles missing strain data gracefully" do
        create(:whoop_cycle, user: user, start_at: 1.day.ago, recovery_score: 75, hrv_rmssd_ms: 45, resting_hr: 58, strain: nil)

        result = BiometricAggregator.new(user).biometrics
        expect(result[:recent_load_ratio]).to eq(1.0)
      end
    end
  end
end
