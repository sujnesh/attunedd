require "rails_helper"

RSpec.describe ProgressionJob, type: :job do
  describe "#perform" do
    let!(:user) { create(:user) }
    let!(:plan) { create(:plan, user: user, active: true) }

    it "processes users with active plans" do
      expect_any_instance_of(ProgressionEngine).to receive(:run!)
      ProgressionJob.new.perform
    end

    it "handles errors per user without failing the job" do
      allow_any_instance_of(ProgressionEngine).to receive(:run!).and_raise(StandardError, "test error")

      expect { ProgressionJob.new.perform }.not_to raise_error
    end

    it "skips users without active plans" do
      plan.update!(active: false)

      expect(ProgressionEngine).not_to receive(:new)
      ProgressionJob.new.perform
    end
  end
end
