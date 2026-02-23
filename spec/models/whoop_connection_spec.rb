require "rails_helper"

RSpec.describe WhoopConnection, type: :model do
  describe "associations" do
    it "belongs to user" do
      assoc = described_class.reflect_on_association(:user)
      expect(assoc.macro).to eq(:belongs_to)
    end
  end

  describe "validations" do
    it "enforces unique user_id" do
      user = create(:user)
      create(:whoop_connection, user: user)
      duplicate = build(:whoop_connection, user: user)
      expect(duplicate).not_to be_valid
    end
  end

  describe "encryption" do
    it "encrypts access_token" do
      connection = create(:whoop_connection, access_token: "secret_token")
      raw = ActiveRecord::Base.connection.execute(
        "SELECT access_token_ciphertext FROM whoop_connections WHERE id = #{connection.id}"
      ).first
      expect(raw["access_token_ciphertext"]).not_to eq("secret_token")
      expect(connection.reload.access_token).to eq("secret_token")
    end
  end

  describe "#token_expired?" do
    it "returns true when token is expired" do
      connection = build(:whoop_connection, access_token_expires_at: 1.minute.ago)
      expect(connection.token_expired?).to be true
    end

    it "returns false when token is still valid" do
      connection = build(:whoop_connection, access_token_expires_at: 1.hour.from_now)
      expect(connection.token_expired?).to be false
    end
  end

  describe "#token_expiring_soon?" do
    it "returns true when token expires within 5 minutes" do
      connection = build(:whoop_connection, access_token_expires_at: 3.minutes.from_now)
      expect(connection.token_expiring_soon?).to be true
    end

    it "returns false when token has plenty of time" do
      connection = build(:whoop_connection, access_token_expires_at: 1.hour.from_now)
      expect(connection.token_expiring_soon?).to be false
    end
  end

  describe "status enum" do
    it "defaults to connected" do
      connection = described_class.new
      expect(connection.status).to eq("connected")
    end

    it "supports disconnected status" do
      connection = build(:whoop_connection, status: :disconnected)
      expect(connection).to be_disconnected
    end

    it "supports error status" do
      connection = build(:whoop_connection, status: :error)
      expect(connection).to be_error
    end
  end
end
