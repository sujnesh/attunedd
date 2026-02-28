module Mobile
  class EventProcessor
    def self.process(event_type, payload, user)
      processor = new(user, payload)

      case event_type
      when "START_WORKOUT"
        processor.start_workout
      when "LOG_SET"
        processor.log_set
      when "COMPLETE_WORKOUT"
        processor.complete_workout
      when "OVERRIDE_SESSION"
        processor.override_session
      when "INGEST_EXTERNAL_ACTIVITY"
        # TODO
        stub_response
      else
        raise ArgumentError, "Unknown event type: #{event_type}"
      end
    end

    def self.stub_response
      { authoritative_workout: {}, authoritative_policy: {}, override_count: 0 }
    end

    def initialize(user, payload)
      @user = user
      @payload = payload.symbolize_keys
    end

    def start_workout
      mode = @payload[:mode]
      mobile_local_id = @payload[:mobile_local_id]

      workout_log = if mode == "planned"
        planned_session = find_planned_session(@payload[:planned_session_id])
        service = SessionControllerService.new(@user, planned_session)
        service.start_workout
      else
        FreeFormSessionService.new(@user).start_workout
      end

      workout_log.update!(mobile_local_id: mobile_local_id) if mobile_local_id.present?
      workout_log.reload

      build_response(workout_log)
    end

    def log_set
      workout_log = resolve_workout

      if workout_log.planned_session.present?
        log_planned_set(workout_log)
      else
        FreeFormSessionService.new(@user).log_set(
          workout_log,
          exercise_name: @payload[:exercise_name],
          set_number: @payload[:set_number],
          weight: @payload[:weight],
          reps: @payload[:reps],
          rpe: @payload[:rpe],
          confirm_override: @payload[:confirm_override] == true
        )
      end

      workout_log.reload
      build_response(workout_log)
    end

    def complete_workout
      workout_log = resolve_workout_or_start
      sets = @payload[:sets] || []

      sets.each do |set_data|
        set_data = set_data.symbolize_keys
        if workout_log.planned_session.present?
          service = SessionControllerService.new(@user, workout_log.planned_session)
          service.log_set(
            workout_log,
            exercise_name: set_data[:exercise_name],
            set_number: set_data[:set_number],
            weight: set_data[:weight],
            reps: set_data[:reps],
            rpe: set_data[:rpe]
          )
        else
          FreeFormSessionService.new(@user).log_set(
            workout_log,
            exercise_name: set_data[:exercise_name],
            set_number: set_data[:set_number],
            weight: set_data[:weight],
            reps: set_data[:reps],
            rpe: set_data[:rpe]
          )
        end
      end

      if workout_log.planned_session.present?
        service = SessionControllerService.new(@user, workout_log.planned_session)
        service.complete_workout(workout_log)
      else
        FreeFormSessionService.new(@user).complete_workout(workout_log)
      end

      workout_log.reload
      build_response(workout_log)
    end

    def override_session
      mobile_local_id = @payload[:mobile_local_id]
      override_reason = @payload[:override_reason] || "user_requested"

      plan = @user.active_plan
      raise ArgumentError, "No active plan" unless plan

      engine = RecommendationEngine.new(@user)
      result = engine.override_rest

      planned_session = plan.planned_sessions.find_or_create_by!(date: Date.current) do |session|
        session.session_type = result.session_type
        session.session_json = result.session_json
      end

      if planned_session.rest_day?
        planned_session.update!(session_type: result.session_type, session_json: result.session_json)
      end

      service = SessionControllerService.new(@user, planned_session)
      workout_log = service.start_workout_with_override
      workout_log.update!(
        mobile_local_id: mobile_local_id,
        override_reason: override_reason
      )
      workout_log.reload

      build_response(workout_log)
    end

    private

    def find_planned_session(id)
      PlannedSession.joins(:plan).where(plans: { user_id: @user.id }).find(id)
    end

    def resolve_workout
      if @payload[:workout_log_id].present?
        @user.workout_logs.find(@payload[:workout_log_id])
      elsif @payload[:mobile_local_id].present?
        @user.workout_logs.find_by!(mobile_local_id: @payload[:mobile_local_id])
      else
        raise ArgumentError, "workout_log_id or mobile_local_id required"
      end
    end

    def resolve_workout_or_start
      resolve_workout
    rescue ActiveRecord::RecordNotFound, ArgumentError
      result = start_workout
      @user.workout_logs.find(result[:authoritative_workout][:workout_log_id])
    end

    def log_planned_set(workout_log)
      service = SessionControllerService.new(@user, workout_log.planned_session)
      service.log_set(
        workout_log,
        exercise_name: @payload[:exercise_name],
        set_number: @payload[:set_number],
        weight: @payload[:weight],
        reps: @payload[:reps],
        rpe: @payload[:rpe],
        confirm_override: @payload[:confirm_override] == true
      )
    end

    def build_response(workout_log)
      snapshot = WorkoutSnapshotSerializer.call(workout_log)
      {
        authoritative_state: {
          workout_log: {
            id: workout_log.id,
            server_id: workout_log.id.to_s,
            status: snapshot[:status],
            actual_stress: snapshot[:actual_stress],
            allowed_stress: snapshot[:allowed_stress],
            planned_stress: workout_log.planned_stress || 0,
            capacity_score: workout_log.capacity_score || 1.0,
            coaching_mode: workout_log.coaching_mode,
            override_flag: workout_log.override_flag || false,
            started_at: workout_log.started_at&.iso8601,
            completed_at: workout_log.completed_at&.iso8601,
            mobile_local_id: workout_log.mobile_local_id
          },
          exercise_sets: (snapshot[:exercise_set_logs] || []).map { |s|
            s.merge(cap_override: s[:cap_override] || false)
          },
          policy_snapshot: {
            projected_adaptation_score: snapshot[:projected_adaptation_score],
            risk_band: snapshot[:risk_band],
            policy_caps: snapshot[:policy_caps],
            policy_reasons: workout_log.policy_reasons || [],
            penalties: workout_log.policy_penalties,
            raw_metrics: workout_log.raw_metrics
          }
        },
        override_count: workout_log.session_override_count
      }
    end
  end
end
