module Api
  class BaseController < ActionController::API
    before_action :authenticate_token!

    private

    def authenticate_token!
      token = request.headers["Authorization"]&.delete_prefix("Bearer ")

      if token.blank?
        render json: { error: "Unauthorized" }, status: :unauthorized
        return
      end

      @current_user = User.find_by(api_token: token)

      unless @current_user
        render json: { error: "Unauthorized" }, status: :unauthorized
      end
    end

    def current_user
      @current_user
    end
  end
end
