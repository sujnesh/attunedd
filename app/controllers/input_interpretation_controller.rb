class InputInterpretationController < ApplicationController
  before_action :authenticate_user!

  def create
    raw_text = params[:raw_text].to_s
    if raw_text.length > 500
      render json: { error: "Input too long (max 500 characters)" }, status: :unprocessable_entity
      return
    end

    result = InputInterpretationService.new(raw_text).call
    render json: result
  end
end
