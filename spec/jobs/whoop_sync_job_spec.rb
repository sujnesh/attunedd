require "rails_helper"

RSpec.describe WhoopSyncJob, type: :job do
  describe "#perform" do
    it "calls SyncService for the given user" do
      user = create(:user)
      create(:whoop_connection, user: user)

      sync_service = instance_double(Whoop::SyncService)
      allow(Whoop::SyncService).to receive(:new).with(user).and_return(sync_service)
      allow(sync_service).to receive(:sync!)

      described_class.new.perform(user.id)

      expect(sync_service).to have_received(:sync!)
    end

    it "discards when user not found" do
      expect { described_class.perform_now(0) }.not_to raise_error
    end
  end
end
