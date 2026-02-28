class SessionResolver
  def initialize(plan)
    @plan = plan
  end

  # Returns the PlannedSession for a given date, creating it if needed
  def resolve(date)
    @plan.planned_sessions.find_or_create_by!(date: date) do |session|
      template = template_for(date)
      session.session_type = template["session_type"]
      session.session_json = template
    end
  end

  # Returns existing PlannedSession or a read-only template hash (no DB write)
  def peek(date)
    @plan.planned_sessions.find_by(date: date) || template_for(date)
  end

  # Returns the day index (0=Monday, 6=Sunday) for a given date
  def day_index(date)
    # Ruby: 0=Sunday..6=Saturday → convert to 0=Monday..6=Sunday
    (date.wday - 1) % 7
  end

  private

  def template_for(date)
    week_template = @plan.plan_json
    idx = day_index(date)
    week_template[idx] || { "session_type" => "rest", "blocks" => [] }
  end
end
