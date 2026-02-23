class SettingsController < ApplicationController
  before_action :authenticate_user!

  def show
    @preference = current_user.workout_preference
  end
end
