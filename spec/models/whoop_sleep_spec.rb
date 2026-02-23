require "rails_helper"

RSpec.describe WhoopSleep, type: :model do
  describe "validations" do
    it "requires whoop_id" do
      sleep_record = build(:whoop_sleep, whoop_id: nil)
      expect(sleep_record).not_to be_valid
    end
  end

  describe "scopes" do
    let(:user) { create(:user) }

    it ".not_naps excludes naps" do
      sleep_record = create(:whoop_sleep, user: user, is_nap: false)
      nap = create(:whoop_sleep, user: user, whoop_id: "nap_1", is_nap: true)

      expect(described_class.not_naps).to include(sleep_record)
      expect(described_class.not_naps).not_to include(nap)
    end

    it ".recent orders by start_at desc" do
      old = create(:whoop_sleep, user: user, whoop_id: "old", start_at: 3.days.ago)
      recent = create(:whoop_sleep, user: user, whoop_id: "new", start_at: 1.day.ago)

      expect(described_class.recent.first).to eq(recent)
    end
  end
end
