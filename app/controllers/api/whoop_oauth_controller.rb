module Api
  class WhoopOauthController < BaseController
    def start
      oauth = Whoop::OAuthService.new
      state = SecureRandom.hex(24)
      render json: { authorize_url: oauth.authorize_url(state: state), state: state }
    end

    def callback
      if params[:error].present?
        render json: { error: "WHOOP authorization denied" }, status: :unprocessable_entity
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

      render json: { status: "connected", whoop_user_id: profile[:user_id] }
    rescue Faraday::Error => e
      render json: { error: "Failed to connect WHOOP: #{e.message}" }, status: :unprocessable_entity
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
