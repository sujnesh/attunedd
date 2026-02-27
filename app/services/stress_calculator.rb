class StressCalculator
  CARDIO_TYPES = %w[zone2_run intervals tempo long_run].freeze

  ZONE_INTENSITY = {
    2 => 1.0,
    3 => 1.4,
    4 => 1.8,
    5 => 1.8
  }.freeze

  # Stress for a single set: weight × reps × fatigue modifier
  # Higher RPE = more stress (closer to failure)
  def self.set_stress(weight:, reps:, rpe:)
    weight.to_f * reps.to_i * (1 + (10 - rpe.to_f) * 0.05)
  end

  # Estimate total session stress from session_json template
  def self.planned_stress(session_json)
    return 0.0 unless session_json.is_a?(Hash)

    session_type = session_json["session_type"].to_s

    if cardio_type?(session_type)
      planned_cardio_stress(session_json)
    else
      planned_strength_stress(session_json)
    end
  end

  def self.cardio_type?(session_type)
    CARDIO_TYPES.include?(session_type.to_s)
  end

  private_class_method def self.planned_strength_stress(session_json)
    total = 0.0

    session_json["blocks"]&.each do |block|
      block["exercises"]&.each do |ex|
        sets = ex["sets"].to_i
        next if sets.zero?

        mid_reps = midpoint_reps(ex["rep_range"])
        rpe = ex["rpe_target"].to_f
        rpe = 7.0 if rpe.zero?

        # Use weight=1.0 as normalizer since we don't know actual weights yet
        sets.times do
          total += set_stress(weight: 1.0, reps: mid_reps, rpe: rpe)
        end
      end
    end

    total
  end

  private_class_method def self.planned_cardio_stress(session_json)
    total = 0.0

    session_json["blocks"]&.each do |block|
      block["exercises"]&.each do |ex|
        duration = ex["duration_minutes"].to_f
        intensity = ZONE_INTENSITY[normalize_zone(ex["zone"])] || 1.0

        total += duration * intensity
      end
    end

    total
  end

  private_class_method def self.normalize_zone(zone)
    case zone
    when Integer
      zone
    when String
      zone.scan(/\d+/).first.to_i
    else
      0
    end
  end

  private_class_method def self.midpoint_reps(rep_range)
    return 10 if rep_range.blank?

    parts = rep_range.to_s.split("-").map(&:to_i)
    if parts.length == 2
      (parts[0] + parts[1]) / 2.0
    else
      parts[0].zero? ? 10 : parts[0]
    end
  end
end
