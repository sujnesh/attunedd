module Whoop
  class SyncService
    SYNC_DAYS = 14

    def initialize(user)
      @user = user
      @connection = user.whoop_connection
    end

    def sync!
      raise ActiveRecord::RecordNotFound, "No WHOOP connection" unless @connection&.connected?

      client = ApiClient.new(whoop_connection: @connection)
      start_date = SYNC_DAYS.days.ago.beginning_of_day

      sync_cycles(client, start_date)
      sync_recoveries(client, start_date)
      sync_sleeps(client, start_date)
      sync_workouts(client, start_date)

      @connection.update!(last_synced_at: Time.current)
    rescue Whoop::ApiError => e
      @connection&.update!(status: :error)
      raise
    end

    private

    def sync_cycles(client, start_date)
      records = client.cycles(start_date: start_date)

      records.each do |data|
        cycle = @user.whoop_cycles.find_or_initialize_by(whoop_id: data[:id].to_s)
        score = data[:score] || {}

        cycle.assign_attributes(
          start_at: data[:start],
          end_at: data[:end],
          strain: score[:strain],
          kilojoule: score[:kilojoule],
          avg_hr: score[:average_heart_rate],
          max_hr: score[:max_heart_rate],
          raw_json: data
        )
        cycle.save!
      end
    end

    # Recovery is a separate endpoint in WHOOP v2 API, keyed by cycle_id
    def sync_recoveries(client, start_date)
      records = client.recoveries(start_date: start_date)

      records.each do |data|
        cycle = @user.whoop_cycles.find_by(whoop_id: data[:cycle_id].to_s)
        next unless cycle

        score = data[:score] || {}
        cycle.update!(
          recovery_score: score[:recovery_score],
          hrv_rmssd_ms: score[:hrv_rmssd_milli],
          resting_hr: score[:resting_heart_rate],
          spo2_pct: score[:spo2_percentage],
          skin_temp_c: score[:skin_temp_celsius],
          recovery_score_state: data[:score_state]
        )
      end
    end

    def sync_sleeps(client, start_date)
      records = client.sleeps(start_date: start_date)

      records.each do |data|
        sleep_record = @user.whoop_sleeps.find_or_initialize_by(whoop_id: data[:id].to_s)
        score = data[:score] || {}

        sleep_record.assign_attributes(
          start_at: data[:start],
          end_at: data[:end],
          is_nap: data[:nap] || false,
          sleep_performance_pct: score[:sleep_performance_percentage],
          sleep_consistency_pct: score[:sleep_consistency_percentage],
          sleep_efficiency_pct: score[:sleep_efficiency_percentage],
          respiratory_rate: score[:respiratory_rate],
          raw_json: data
        )
        sleep_record.save!
      end
    end

    def sync_workouts(client, start_date)
      records = client.workouts(start_date: start_date)

      records.each do |data|
        workout = @user.whoop_workouts.find_or_initialize_by(whoop_id: data[:id].to_s)
        score = data[:score] || {}

        workout.assign_attributes(
          sport_name: data[:sport_name] || data[:sport_id].to_s,
          start_at: data[:start],
          end_at: data[:end],
          strain: score[:strain],
          avg_hr: score[:average_heart_rate],
          max_hr: score[:max_heart_rate],
          kilojoule: score[:kilojoule],
          distance_m: score[:distance_meter],
          zone_durations: score[:zone_durations],
          raw_json: data
        )
        workout.save!
      end
    end
  end
end
