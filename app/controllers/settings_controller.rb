class SettingsController < ApplicationController
  before_action :authenticate_user!

  def show
    @preference = current_user.workout_preference
    @whoop_connection = current_user.whoop_connection
  end
end
