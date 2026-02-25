class WhoopSyncAllJob < ApplicationJob
  queue_as :default

  def perform
    WhoopConnection.connected.find_each do |conn|
      WhoopSyncJob.perform_later(conn.user_id)
    end
  end
end
