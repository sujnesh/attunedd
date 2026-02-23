module ApplicationHelper
  def recovery_text_class(color)
    case color
    when "green" then "text-teal-300"
    when "yellow" then "text-amber-300"
    when "red" then "text-orange-400"
    else "text-neutral-400"
    end
  end

  def recovery_bg_class(color)
    case color
    when "green" then "bg-teal-400/15"
    when "yellow" then "bg-amber-300/15"
    when "red" then "bg-orange-400/15"
    else "bg-neutral-800"
    end
  end

  def recovery_border_class(color)
    case color
    when "green" then "border-teal-400/20"
    when "yellow" then "border-amber-300/20"
    when "red" then "border-orange-400/20"
    else "border-neutral-800"
    end
  end

  def coaching_mode_classes(mode)
    case mode.to_s
    when "push"              then "bg-teal-400/10 text-teal-300 ring-1 ring-teal-400/20"
    when "fatigue_management" then "bg-amber-400/10 text-amber-300 ring-1 ring-amber-400/20"
    else                          "bg-neutral-800 text-ivory ring-1 ring-ivory/15"
    end
  end

  def coaching_mode_label(mode)
    mode.to_s.titleize.gsub("_", " ")
  end

  def session_type_label(type)
    type.to_s.titleize.gsub("_", " ")
  end

  def capacity_color_classes(score)
    if score >= 1.0
      "bg-teal-400 text-teal-300"
    elsif score >= 0.85
      "bg-sky-400 text-sky-300"
    else
      "bg-amber-400 text-amber-300"
    end
  end

  def compliance_color_class(ratio)
    if ratio >= 0.8  then "text-teal-300"
    elsif ratio >= 0.6 then "text-amber-300"
    else "text-orange-400"
    end
  end

  def deficit_bar_color(ratio)
    if ratio >= 1.0  then "bg-teal-400"
    elsif ratio >= 0.6 then "bg-sky-400"
    elsif ratio >= 0.3 then "bg-amber-400"
    else "bg-orange-400"
    end
  end
end
