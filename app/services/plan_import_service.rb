class PlanImportService
  Result = Data.define(:adjustments, :warnings, :error)

  SYSTEM_PROMPT = <<~PROMPT
    You are a training plan analyzer. Given a user's description of their current training plan,
    extract the frequency and any muscle group biases compared to a balanced program.
    A bias > 1.0 means they train that muscle more than average, < 1.0 means less.
    Only include muscles that deviate from 1.0.
    Valid muscle groups: chest, back, quads, hamstrings, glutes, front_delts, side_delts, rear_delts, biceps, triceps, calves.
  PROMPT

  RESPONSE_FORMAT = {
    type: "json_schema",
    json_schema: {
      name: "plan_import",
      strict: true,
      schema: {
        type: "object",
        properties: {
          frequency_per_week: { type: "integer", description: "Number of training days per week" },
          movement_bias: {
            type: "object",
            description: "Muscle group bias multipliers (1.0 = balanced, >1.0 = emphasis, <1.0 = less)",
            additionalProperties: { type: "number" }
          },
          notes: { type: "string", description: "Brief summary of the plan structure" }
        },
        required: %w[frequency_per_week movement_bias notes],
        additionalProperties: false
      }
    }
  }.freeze

  def initialize(user, raw_text, llm_client: LLM::Client.build)
    @user = user
    @raw_text = raw_text
    @llm_client = llm_client
  end

  def call
    parsed = @llm_client.structured_completion(
      system_prompt: SYSTEM_PROMPT,
      user_prompt: "Here is my current training plan:\n\n#{@raw_text}",
      response_format: RESPONSE_FORMAT
    )

    frequency = parsed["frequency_per_week"].to_i
    movement_bias = parsed["movement_bias"] || {}
    notes = parsed["notes"]

    adjustments = []
    warnings = []

    # Update days_per_week if it differs from preference
    prefs = @user.workout_preference
    if prefs && frequency.between?(3, 6) && frequency != prefs.days_per_week
      prefs.update!(days_per_week: frequency)
      adjustments << "Updated training frequency to #{frequency} days/week"
    end

    # Generate plan with updated preferences
    plan = PlanGenerator.new(@user.reload).generate!

    # Compute custom_weekly_targets by applying bias multipliers to base targets
    base_targets = WeeklyTargets.for(
      training_type: prefs&.training_type,
      primary_goal: prefs&.primary_goal
    )

    custom_targets = {}
    base_targets.each do |muscle, target|
      bias = movement_bias[muscle]&.to_f || 1.0
      adjusted = (target * bias).round
      custom_targets[muscle] = adjusted if adjusted != target
    end

    if custom_targets.any?
      plan.update!(custom_weekly_targets: custom_targets)
      adjustments << "Applied volume biases: #{custom_targets.map { |m, v| "#{m.titleize} → #{v}" }.join(', ')}"
    end

    adjustments << "Plan notes: #{notes}" if notes.present?

    Result.new(adjustments: adjustments, warnings: warnings, error: nil)
  rescue LLM::ParseError => e
    Result.new(adjustments: [], warnings: [], error: "Could not parse plan description: #{e.message}")
  end
end
