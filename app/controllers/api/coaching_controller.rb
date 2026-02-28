module Api
  class CoachingController < BaseController
    # GET /api/coaching/today
    # Returns coaching lines for the current day without requiring an active workout.
    def today
      capacity = CapacityCalculator.for_user(current_user).capacity_score
      engine = CoachPolicyEngine.new(current_user)

      policy = engine.evaluate(
        intended_muscles: today_intended_muscles,
        capacity_score: capacity,
        session_has_heavy_neural: today_has_heavy_neural?
      )

      compliance = begin
        ComplianceTracker.new(current_user).breakdown
      rescue
        []
      end

      coaching = CoachingLineEngine.call(
        penalties: policy.penalties.map(&:to_h),
        raw_metrics: policy.raw_metrics,
        capacity_score: capacity,
        risk_band: policy.risk_band,
        coaching_mode: derive_coaching_mode(capacity),
        compliance_breakdown: compliance
      )

      render json: {
        adaptation_score: policy.projected_adaptation_score,
        risk_band: policy.risk_band.to_s,
        coaching: {
          headline: coaching.headline,
          tone: coaching.tone.to_s,
          primary_factor: coaching.primary_factor,
          nudges: coaching.nudges,
          positive_notes: coaching.positive_notes
        },
        policy_caps: policy.suggested_caps,
        penalties: policy.penalties.map(&:to_h),
        raw_metrics: policy.raw_metrics
      }
    end

    # GET /api/coaching/projections
    # Returns next 2 days of projected sessions and heavy session simulation.
    def projections
      recommendation = RecommendationEngine.new(current_user).recommend
      engine = ProjectionEngine.new(current_user, today_recommendation: recommendation)
      projected = engine.project

      render json: {
        projections: projected.map { |p| serialize_projection(p) },
        heavy_session_simulation: build_heavy_simulation
      }
    end

    private

    def today_intended_muscles
      plan = current_user.active_plan
      return [] unless plan

      session = plan.planned_sessions.find_by(date: Date.current)
      return [] unless session&.session_json

      CoachPolicyEngine.intended_muscles_from_session(session.session_json)
    end

    def today_has_heavy_neural?
      plan = current_user.active_plan
      return false unless plan

      session = plan.planned_sessions.find_by(date: Date.current)
      return false unless session&.session_json

      CoachPolicyEngine.session_has_heavy_neural?(session.session_json)
    end

    def derive_coaching_mode(capacity)
      if capacity > 1.05
        "push"
      elsif capacity < 0.85
        "fatigue_management"
      else
        "maintain"
      end
    end

    def serialize_projection(projection)
      {
        date: projection.date.iso8601,
        session_type: projection.session_type,
        coaching_mode: projection.coaching_mode,
        primary_muscles: projection.primary_muscles,
        rest_reason: projection.rest_reason
      }
    end

    def build_heavy_simulation
      # Need completed workouts to compute meaningful strain ratios
      recent_count = current_user.workout_logs.completed.where(completed_at: 14.days.ago..).count
      return nil if recent_count.zero?

      current_ratio = AttuneddStrainCalculator.rolling_strain_ratio(user: current_user)
      total_7 = AttuneddStrainCalculator.total_asu(user: current_user, days: 7)
      total_14 = AttuneddStrainCalculator.total_asu(user: current_user, days: 14)

      # Simulate adding a heavy session (100 raw stress units) tomorrow
      heavy_asu = AttuneddStrainCalculator.strength_asu(user: current_user, raw_strength_stress: 100.0)
      projected_7 = total_7 + heavy_asu
      projected_14 = total_14 + heavy_asu

      avg_7 = projected_7 / 7.0
      avg_14 = projected_14 / 14.0
      projected_ratio = avg_14.positive? ? (avg_7 / avg_14).round(2) : 1.0

      {
        current_strain_ratio: current_ratio.round(2),
        projected_strain_ratio: projected_ratio,
        heavy_asu: heavy_asu.round(1),
        warning: projected_ratio > 1.25 ? "Heavy session would spike strain ratio above safe threshold" : nil
      }
    end
  end
end
