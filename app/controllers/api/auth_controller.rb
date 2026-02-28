module Api
  class AuthController < BaseController
    skip_before_action :authenticate_token!, only: [:register, :login, :forgot_password, :reset_password]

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

    def forgot_password
      user = User.find_by(email: params[:email])
      if user
        raw_token = user.send(:set_reset_password_token)
        PasswordResetMailer.reset_instructions(user, raw_token).deliver_later
      end
      # Always return success to avoid email enumeration
      render json: { status: "reset_email_sent" }
    end

    def reset_password
      user = User.reset_password_by_token(
        reset_password_token: params[:token],
        password: params[:password],
        password_confirmation: params[:password_confirmation]
      )

      if user.errors.empty?
        token = user.issue_token!
        render json: {
          user: { id: user.id, email: user.email },
          api_token: token,
          token_expires_at: user.token_expires_at.iso8601
        }
      else
        render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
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
