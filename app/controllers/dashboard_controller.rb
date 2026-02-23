class DashboardController < ApplicationController
  before_action :authenticate_user!

  def show
    unless current_user.onboarded?
      redirect_to new_onboarding_path and return
    end

    @plan = current_user.active_plan
    resolver = SessionResolver.new(@plan)
    @today_session = resolver.resolve(Date.current)
  end
end
