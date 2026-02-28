module Api
  class BaseController < ActionController::API
    before_action :authenticate_token!

    rescue_from StandardError do |e|
      Rails.logger.error("Unhandled API error: #{e.class} — #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}")
      render json: { error: "Internal server error" }, status: :internal_server_error
    end

    rescue_from ActiveRecord::RecordNotFound do |e|
      render json: { error: "Not found" }, status: :not_found
    end

    rescue_from ActiveRecord::RecordInvalid do |e|
      render json: { error: e.message }, status: :unprocessable_entity
    end

    rescue_from ActionController::ParameterMissing do |e|
      render json: { error: e.message }, status: :bad_request
    end

    private

    def authenticate_token!
      token = request.headers["Authorization"]&.delete_prefix("Bearer ")

      if token.blank?
        render json: { error: "Unauthorized" }, status: :unauthorized
        return
      end

      @current_user = User.find_by(api_token: token)

      if @current_user.nil?
        render json: { error: "Unauthorized" }, status: :unauthorized
      elsif !@current_user.token_valid?
        render json: { error: "Token expired" }, status: :unauthorized
      end
    end

    def current_user
      @current_user
    end
  end
end
