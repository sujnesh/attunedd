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
  end
end
