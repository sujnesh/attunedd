class PlansController < ApplicationController
  before_action :authenticate_user!

  def show
    @plan = current_user.active_plan

    unless @plan
      redirect_to new_onboarding_path, alert: "Please set up your preferences first." and return
    end

    resolver = SessionResolver.new(@plan)
    @week_start = Date.current.beginning_of_week(:monday)
    @sessions = (0..6).map do |i|
      date = @week_start + i.days
      resolver.resolve(date)
    end
  end
end
