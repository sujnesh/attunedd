module Api
  class AuthController < BaseController
    skip_before_action :authenticate_token!, only: [:register, :login]

    def register
      user = User.new(
        email: params[:email],
        password: params[:password],
        password_confirmation: params[:password_confirmation]
      )

      if user.save
        token = user.issue_token!
        render json: {
          user: { id: user.id, email: user.email },
          api_token: token,
          token_expires_at: user.token_expires_at.iso8601,
          has_preferences: false
        }, status: :created
      else
        render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
      end
    end

    def login
      user = User.find_by(email: params[:email])

      if user&.valid_password?(params[:password])
        token = user.issue_token!
        render json: {
          user: { id: user.id, email: user.email },
          api_token: token,
          token_expires_at: user.token_expires_at.iso8601,
          has_preferences: user.workout_preference.present?
        }
      else
        render json: { error: "Invalid email or password" }, status: :unauthorized
      end
    end

    def refresh
      token = current_user.issue_token!
      render json: {
        api_token: token,
        token_expires_at: current_user.token_expires_at.iso8601
      }
    end

    def logout
      current_user.update!(api_token: nil, token_expires_at: nil)
      render json: { status: "logged_out" }
    end
  end
end
