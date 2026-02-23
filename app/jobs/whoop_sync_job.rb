class WhoopSyncJob < ApplicationJob
  queue_as :default

  retry_on Whoop::ApiError, wait: :polynomially_longer, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(user_id)
    user = User.find(user_id)
    Whoop::SyncService.new(user).sync!
  end
end
