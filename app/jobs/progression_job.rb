class ProgressionJob < ApplicationJob
  queue_as :default

  def perform
    User.joins(:plans).where(plans: { active: true }).distinct.find_each do |user|
      ProgressionEngine.new(user).run!
    rescue => e
      Rails.logger.error("[ProgressionJob] Error for user #{user.id}: #{e.message}")
    end
  end
end
