module Api
  module Mobile
    class EventsController < Api::BaseController
      def create
        event_id = request.headers["Idempotency-Key"]
        device_id = request.headers["X-Device-ID"]
        client_version = request.headers["X-Sync-Version"]&.to_i

        if event_id.blank?
          render json: { status: "error", message: "Idempotency-Key header is required" }, status: :bad_request
          return
        end

        # Idempotency: return cached response if event already processed
        existing = current_user.mobile_events.find_by(event_id: event_id)
        if existing
          render json: existing.response_snapshot
          return
        end

        if client_version.nil?
          render json: { status: "error", message: "X-Sync-Version header is required" }, status: :bad_request
          return
        end

        # Parse body
        event_type = params[:event_type]
        payload = params[:payload]&.to_unsafe_h || {}
        timestamp = params[:timestamp]

        if event_type.blank?
          render json: { status: "error", message: "event_type is required" }, status: :bad_request
          return
        end

        # Process atomically with row-level lock
        begin
          response = nil

          ActiveRecord::Base.transaction do
            locked_user = User.lock.find(current_user.id)

            if client_version != locked_user.sync_version
              if client_version < locked_user.sync_version
                render json: { status: "stale_client", required_version: locked_user.sync_version }, status: :conflict
              else
                render json: { status: "invalid_version" }, status: :conflict
              end
              raise ActiveRecord::Rollback
            end

            result = ::Mobile::EventProcessor.process(event_type, payload, locked_user)

            locked_user.increment!(:sync_version)

            response = {
              status: "accepted",
              authoritative_state: result[:authoritative_state],
              override_count: result[:override_count],
              sync_version: locked_user.sync_version
            }
            response[:debrief] = result[:debrief] if result[:debrief]

            locked_user.mobile_events.create!(
              event_id: event_id,
              device_id: device_id,
              event_type: event_type,
              payload: payload,
              response_snapshot: response,
              sync_version: locked_user.sync_version,
              processed_at: Time.current
            )
          end

          render json: response if response
        rescue ActiveRecord::RecordNotUnique
          existing = current_user.mobile_events.find_by!(event_id: event_id)
          render json: existing.response_snapshot
        rescue ArgumentError => e
          render json: { status: "error", message: e.message }, status: :unprocessable_content
        rescue StandardError => e
          render json: { status: "error", message: "Processing failed: #{e.message}" }, status: :unprocessable_content
        end
      end
    end
  end
end
