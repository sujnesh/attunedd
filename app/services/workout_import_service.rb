class WorkoutImportService
  Result = Data.define(:workout_logs, :warnings, :error)

  SYSTEM_PROMPT = <<~PROMPT
    You are a workout data parser. Given a user's free-text description of their recent workouts,
    extract structured workout data. Parse each workout into exercises with sets, weights, and reps.
    If RPE is not mentioned, estimate based on context (default 7).
    If weight is not mentioned for a bodyweight exercise, use 0.
    Dates should be in YYYY-MM-DD format. If relative dates are used (e.g., "yesterday", "Monday"),
    calculate from today's date which will be provided.
  PROMPT

  RESPONSE_FORMAT = {
    type: "json_schema",
    json_schema: {
      name: "workout_import",
      strict: true,
      schema: {
        type: "object",
        properties: {
          workouts: {
            type: "array",
            items: {
              type: "object",
              properties: {
                date: { type: "string", description: "YYYY-MM-DD" },
                exercises: {
                  type: "array",
                  items: {
                    type: "object",
                    properties: {
                      name: { type: "string" },
                      sets: {
                        type: "array",
                        items: {
                          type: "object",
                          properties: {
                            weight: { type: "number" },
                            reps: { type: "integer" },
                            rpe: { type: "number" }
                          },
                          required: %w[weight reps rpe],
                          additionalProperties: false
                        }
                      }
                    },
                    required: %w[name sets],
                    additionalProperties: false
                  }
                }
              },
              required: %w[date exercises],
              additionalProperties: false
            }
          }
        },
        required: %w[workouts],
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
      user_prompt: "Today is #{Date.current}. Here are my recent workouts:\n\n#{@raw_text}",
      response_format: RESPONSE_FORMAT
    )

    workouts_data = parsed["workouts"]
    return Result.new(workout_logs: [], warnings: [], error: "No workouts found in response") if workouts_data.blank?

    workout_logs = []
    warnings = []

    workouts_data.each do |workout_data|
      log, exercise_warnings = import_workout(workout_data)
      workout_logs << log
      warnings.concat(exercise_warnings)
    end

    Result.new(workout_logs: workout_logs, warnings: warnings, error: nil)
  rescue LLM::ParseError => e
    Result.new(workout_logs: [], warnings: [], error: "Could not parse workout text: #{e.message}")
  end

  private

  def import_workout(workout_data)
    date = Date.parse(workout_data["date"])
    started_at = date.in_time_zone.change(hour: 9)
    completed_at = started_at + 1.hour

    workout_log = @user.workout_logs.create!(
      planned_session: nil,
      status: :completed,
      coaching_mode: "imported",
      started_at: started_at,
      completed_at: completed_at,
      actual_stress: 0.0,
      planned_stress: 0.0,
      allowed_stress: 0.0,
      capacity_score: 1.0
    )

    warnings = []
    total_stress = 0.0

    workout_data["exercises"]&.each do |exercise_data|
      exercise_name = exercise_data["name"]
      catalog_entry = lookup_exercise(exercise_name)

      if catalog_entry.nil?
        warnings << "Unknown exercise '#{exercise_name}' — imported but won't count toward deficit tracking"
      end

      exercise_data["sets"]&.each_with_index do |set_data, idx|
        weight = set_data["weight"].to_f
        reps = set_data["reps"].to_i
        rpe = set_data["rpe"].to_f
        rpe = 7.0 if rpe.zero?

        stress = if weight > 0
          StressCalculator.set_stress(weight: weight, reps: reps, rpe: rpe)
        else
          reps * rpe
        end

        total_stress += stress

        workout_log.exercise_set_logs.create!(
          exercise_name: exercise_name,
          set_number: idx + 1,
          weight: weight > 0 ? weight : nil,
          reps: reps,
          rpe: rpe,
          stress_units: stress,
          muscle_group: catalog_entry&.primary_muscle,
          movement_pattern: catalog_entry&.movement_pattern
        )
      end
    end

    workout_log.update!(actual_stress: total_stress)
    [workout_log, warnings]
  end

  def lookup_exercise(name)
    # Exact match first
    entry = ExerciseCatalog.lookup(name)
    return entry if entry

    # Fuzzy fallback: case-insensitive match against catalog names
    ExerciseCatalog::EXERCISES.find { |e| e.name.downcase == name.downcase }
  end
end
