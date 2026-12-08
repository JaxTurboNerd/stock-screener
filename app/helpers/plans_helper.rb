module PlansHelper
  def format_currency_compact(value)
    number = value.to_f
    abs = number.abs
    formatted = if abs >= 1_000_000
      "$#{format('%.1f', number / 1_000_000)}M"
    elsif abs >= 1_000
      "$#{format('%.0f', number / 1_000)}k"
    else
      number_to_currency(number, precision: 0)
    end
    formatted.sub(".0M", "M")
  end

  def format_currency(value)
    number_to_currency(value.to_f, precision: 0)
  end

  def format_percent(value, precision: 1)
    number_to_percentage(value.to_f * 100, precision: precision)
  end

  def milestone_years(milestones)
    milestones.map { |m| m["year"] }.compact
  end
end
