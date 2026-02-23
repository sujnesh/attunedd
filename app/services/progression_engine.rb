class ProgressionEngine
  STRENGTH_TREND_WEEKS = 3
  E1RM_DECLINE_THRESHOLD = 0.05  # 5% drop
  FATIGUE_HIGH = 0.7
  FATIGUE_STABLE_RANGE = (0.7..1.1)

  def initialize(user)
    @user = user
    @plan = user.active_plan
  end

  def run!
    return unless @plan

    target_week = Date.current.beginning_of_week
    return if already_applied?(target_week)

    decision = analyze
    apply_adjustment(decision, target_week)
  end

  def analyze
    return { type: :hold, reason: "No plan" } unless @plan
    return { type: :hold, reason: "Insufficient data" } if completed_weeks < STRENGTH_TREND_WEEKS

    capacity = CapacityCalculator.for_user(@user).capacity_score

    if declining_strength?
      { type: :deload, reason: "Declining e1RM in #{declining_exercises.length} exercise(s)", capacity: capacity }
    elsif high_fatigue?(capacity)
      { type: :hold, reason: "High fatigue (capacity #{(capacity * 100).round}%)", capacity: capacity }
    elsif rising_strength? && stable_fatigue?(capacity)
      { type: :volume_increase, reason: "Positive trend with stable fatigue", capacity: capacity }
    else
      { type: :hold, reason: "Maintaining current volume", capacity: capacity }
    end
  end

  private

  def already_applied?(week)
    @plan.plan_adjustments.for_week(week).exists?
  end

  def completed_weeks
    oldest = @user.workout_logs.completed.minimum(:completed_at)
    return 0 unless oldest

    ((Date.current - oldest.to_date) / 7).floor
  end

  # Compute e1RM per exercise per week
  def weekly_e1rm
    @weekly_e1rm ||= begin
      logs = @user.workout_logs.completed
                   .where(completed_at: (STRENGTH_TREND_WEEKS + 1).weeks.ago..)
                   .includes(:exercise_set_logs)

      by_exercise = Hash.new { |h, k| h[k] = {} }

      logs.each do |wl|
        week = wl.completed_at.to_date.beginning_of_week

        wl.exercise_set_logs.each do |set|
          next unless set.e1rm

          key = set.exercise_name
          by_exercise[key][week] = [by_exercise[key][week].to_f, set.e1rm].max
        end
      end

      by_exercise
    end
  end

  def declining_exercises
    @declining_exercises ||= weekly_e1rm.select do |_name, weeks_data|
      sorted = weeks_data.sort_by(&:first)
      next false if sorted.length < STRENGTH_TREND_WEEKS

      recent = sorted.last(STRENGTH_TREND_WEEKS).map(&:last)
      first_val = recent.first
      next false if first_val.zero?

      (recent.first - recent.last) / recent.first > E1RM_DECLINE_THRESHOLD
    end.keys
  end

  def declining_strength?
    total_exercises = weekly_e1rm.keys.length
    return false if total_exercises.zero?

    declining_exercises.length >= (total_exercises / 3.0).ceil
  end

  def rising_strength?
    weekly_e1rm.any? do |_name, weeks_data|
      sorted = weeks_data.sort_by(&:first)
      next false if sorted.length < STRENGTH_TREND_WEEKS

      recent = sorted.last(STRENGTH_TREND_WEEKS).map(&:last)
      recent.each_cons(2).all? { |a, b| b >= a }
    end
  end

  def high_fatigue?(capacity)
    capacity < FATIGUE_HIGH
  end

  def stable_fatigue?(capacity)
    FATIGUE_STABLE_RANGE.include?(capacity)
  end

  def apply_adjustment(decision, target_week)
    previous_json = @plan.plan_json.deep_dup

    case decision[:type]
    when :volume_increase
      apply_volume_increase
    when :deload
      apply_deload
    when :hold
      # No changes to plan_json
    end

    @plan.plan_adjustments.create!(
      adjustment_type: decision[:type],
      details_json: decision,
      previous_plan_json: previous_json,
      week_of: target_week,
      applied_at: Time.current
    )
  end

  # Add 1 set to exercises that have 3+ sets
  def apply_volume_increase
    plan_json = @plan.plan_json
    return unless plan_json.is_a?(Array)

    plan_json.each do |day|
      next unless day.is_a?(Hash) && day["blocks"]

      day["blocks"].each do |block|
        next if block["name"]&.downcase&.include?("warmup")
        next if block["name"]&.downcase&.include?("cooldown")

        block["exercises"]&.each do |ex|
          sets = ex["sets"].to_i
          ex["sets"] = sets + 1 if sets >= 3
        end
      end
    end

    @plan.update!(plan_json: plan_json)
  end

  # Sets × 0.6 (rounded), RPE - 2
  def apply_deload
    plan_json = @plan.plan_json
    return unless plan_json.is_a?(Array)

    plan_json.each do |day|
      next unless day.is_a?(Hash) && day["blocks"]

      day["blocks"].each do |block|
        next if block["name"]&.downcase&.include?("warmup")
        next if block["name"]&.downcase&.include?("cooldown")

        block["exercises"]&.each do |ex|
          if ex["sets"]
            ex["sets"] = (ex["sets"].to_i * 0.6).ceil
            ex["sets"] = 1 if ex["sets"] < 1
          end

          if ex["rpe_target"]
            ex["rpe_target"] = [ex["rpe_target"].to_f - 2, 4].max
          end
        end
      end
    end

    @plan.update!(plan_json: plan_json)
  end
end
