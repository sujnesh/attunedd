class CoachDecisionPresenter
  CACHE_TTL = 1.day
  BAND_LABELS = { optimal: "Optimal", suboptimal: "Suboptimal", high_risk: "High Risk" }.freeze
  BAND_COLORS = { optimal: "teal", suboptimal: "amber", high_risk: "orange" }.freeze

  attr_reader :score, :band, :reasons, :override_warning, :available

  def initialize(user:, intended_muscles: [], capacity_score: 1.0, session_has_heavy_neural: false)
    policy = fetch_or_evaluate(user, intended_muscles, capacity_score, session_has_heavy_neural)
    @score = policy.projected_adaptation_score
    @band = policy.risk_band
    @reasons = policy.reasons.first(3)
    @override_warning = policy.override_required
    @available = true
  rescue => e
    Rails.logger.error("[CoachDecisionPresenter] #{e.class}: #{e.message}")
    @available = false
  end

  def band_label       = BAND_LABELS.fetch(band, "Unknown")
  def band_color       = BAND_COLORS.fetch(band, "neutral")
  def score_text_class = "text-#{band_color}-300"
  def badge_classes    = "bg-#{band_color}-400/15 text-#{band_color}-300 border-#{band_color}-400/20"
  def unavailable?     = !available

  def self.bust_cache(user)
    Rails.cache.delete(cache_key(user))
  end

  def self.cache_key(user)
    "coach_decision/#{user.id}/#{Date.current}"
  end

  private

  def fetch_or_evaluate(user, intended_muscles, capacity_score, session_has_heavy_neural)
    Rails.cache.fetch(self.class.cache_key(user), expires_in: CACHE_TTL) do
      CoachPolicyEngine.new(user).evaluate(
        intended_muscles: intended_muscles,
        capacity_score: capacity_score,
        session_has_heavy_neural: session_has_heavy_neural
      )
    end
  end
end
