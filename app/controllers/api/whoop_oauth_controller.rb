module Api
  class WhoopOauthController < BaseController
    skip_before_action :authenticate!, only: [:callback]

    def start
      oauth = Whoop::OAuthService.new
      state = SecureRandom.hex(24)
      # Store state with user ID so callback can find the user
      Rails.cache.write("whoop_oauth_#{state}", current_user.id, expires_in: 10.minutes)
      render json: { authorize_url: oauth.authorize_url(state: state), state: state }
    end

    def callback
      if params[:error].present?
        redirect_to "attunedd://whoop/callback?error=denied", allow_other_host: true
        return
      end

      user_id = Rails.cache.read("whoop_oauth_#{params[:state]}")
      unless user_id
        redirect_to "attunedd://whoop/callback?error=invalid_state", allow_other_host: true
        return
      end

      user = User.find(user_id)
      Rails.cache.delete("whoop_oauth_#{params[:state]}")

      oauth = Whoop::OAuthService.new
      tokens = oauth.exchange_code(code: params[:code])

      client = Whoop::ApiClient.new(access_token: tokens[:access_token])
      profile = client.profile

      connection = user.whoop_connection || user.build_whoop_connection
      connection.assign_attributes(
        whoop_user_id: profile[:user_id],
        access_token: tokens[:access_token],
        refresh_token: tokens[:refresh_token],
        access_token_expires_at: Time.current + tokens[:expires_in].to_i.seconds,
        scopes: tokens[:scope],
        status: :connected
      )
      connection.save!

      WhoopSyncJob.perform_later(user.id)

      redirect_to "attunedd://whoop/callback?status=connected", allow_other_host: true
    rescue Faraday::Error => e
      redirect_to "attunedd://whoop/callback?error=#{CGI.escape(e.message)}", allow_other_host: true
    end

    def disconnect
      connection = current_user.whoop_connection
      connection&.update!(status: :disconnected)
      render json: { status: "disconnected" }
    end

    def sync_now
      if current_user.whoop_connected?
        WhoopSyncJob.perform_later(current_user.id)
        render json: { status: "sync_started" }
      else
        render json: { error: "Please connect WHOOP first" }, status: :unprocessable_entity
      end
    end

    def recent
      cycles = current_user.whoop_cycles
        .where(start_at: 7.days.ago..)
        .order(start_at: :desc)
        .limit(7)

      sleeps = current_user.whoop_sleeps
        .where(start_at: 7.days.ago.., is_nap: false)
        .order(start_at: :desc)
        .limit(7)

      render json: {
        cycles: cycles.map { |c|
          {
            date: c.start_at.to_date.iso8601,
            recovery_score: c.recovery_score,
            hrv_rmssd: c.hrv_rmssd_ms&.round(1),
            resting_hr: c.resting_hr,
            strain: c.strain&.round(1)
          }
        },
        sleep: sleeps.map { |s|
          hours = s.start_at && s.end_at ? ((s.end_at - s.start_at) / 1.hour).round(1) : nil
          {
            date: s.start_at.to_date.iso8601,
            performance_percentage: s.sleep_performance_pct&.round(0),
            efficiency: s.sleep_efficiency_pct&.round(0),
            total_sleep_hours: hours
          }
        }
      }
    end
  end
end
