class WhoopOauthController < ApplicationController
  before_action :authenticate_user!

  def start
    state = SecureRandom.hex(24)
    session[:whoop_oauth_state] = state

    oauth = Whoop::OAuthService.new
    redirect_to oauth.authorize_url(state: state), allow_other_host: true
  end

  def callback
    if params[:state] != session.delete(:whoop_oauth_state)
      redirect_to settings_path, alert: "Invalid OAuth state. Please try again."
      return
    end

    if params[:error].present?
      redirect_to settings_path, alert: "WHOOP authorization denied."
      return
    end

    oauth = Whoop::OAuthService.new
    tokens = oauth.exchange_code(code: params[:code])

    client = Whoop::ApiClient.new(access_token: tokens[:access_token])
    profile = client.profile

    connection = current_user.whoop_connection || current_user.build_whoop_connection
    connection.assign_attributes(
      whoop_user_id: profile[:user_id],
      access_token: tokens[:access_token],
      refresh_token: tokens[:refresh_token],
      access_token_expires_at: Time.current + tokens[:expires_in].to_i.seconds,
      scopes: tokens[:scope],
      status: :connected
    )
    connection.save!

    WhoopSyncJob.perform_later(current_user.id)

    redirect_to settings_path, notice: "WHOOP connected successfully!"
  rescue Faraday::Error => e
    redirect_to settings_path, alert: "Failed to connect WHOOP: #{e.message}"
  end

  def disconnect
    connection = current_user.whoop_connection
    connection&.update!(status: :disconnected)
    redirect_to settings_path, notice: "WHOOP disconnected."
  end

  def sync_now
    if current_user.whoop_connected?
      WhoopSyncJob.perform_later(current_user.id)
      redirect_to settings_path, notice: "Sync started. Data will update shortly."
    else
      redirect_to settings_path, alert: "Please connect WHOOP first."
    end
  end
end
