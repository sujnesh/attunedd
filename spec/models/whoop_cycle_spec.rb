require "rails_helper"

RSpec.describe WhoopCycle, type: :model do
  describe "validations" do
    it "requires whoop_id" do
      cycle = build(:whoop_cycle, whoop_id: nil)
      expect(cycle).not_to be_valid
    end

    it "enforces unique whoop_id per user" do
      user = create(:user)
      create(:whoop_cycle, user: user, whoop_id: "abc")
      duplicate = build(:whoop_cycle, user: user, whoop_id: "abc")
      expect(duplicate).not_to be_valid
    end
  end

  describe "#recovery_color" do
    it "returns green for scores >= 67" do
      cycle = build(:whoop_cycle, recovery_score: 80)
      expect(cycle.recovery_color).to eq("green")
    end

    it "returns green at boundary 67" do
      cycle = build(:whoop_cycle, recovery_score: 67)
      expect(cycle.recovery_color).to eq("green")
    end

    it "returns yellow for scores 34-66" do
      cycle = build(:whoop_cycle, recovery_score: 50)
      expect(cycle.recovery_color).to eq("yellow")
    end

    it "returns red for scores <= 33" do
      cycle = build(:whoop_cycle, recovery_score: 20)
      expect(cycle.recovery_color).to eq("red")
    end

    it "returns nil when no recovery_score" do
      cycle = build(:whoop_cycle, recovery_score: nil)
      expect(cycle.recovery_color).to be_nil
    end
  end

  describe "scopes" do
    let(:user) { create(:user) }

    it ".with_recovery returns only cycles with recovery scores" do
      with_recovery = create(:whoop_cycle, user: user, recovery_score: 75)
      without_recovery = create(:whoop_cycle, user: user, whoop_id: "no_recovery", recovery_score: nil)

      expect(described_class.with_recovery).to include(with_recovery)
      expect(described_class.with_recovery).not_to include(without_recovery)
    end

    it ".recent orders by start_at desc" do
      old = create(:whoop_cycle, user: user, whoop_id: "old", start_at: 3.days.ago)
      recent = create(:whoop_cycle, user: user, whoop_id: "new", start_at: 1.day.ago)

      expect(described_class.recent.first).to eq(recent)
    end
  end
end
