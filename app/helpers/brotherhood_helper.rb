module BrotherhoodHelper
  TREND_DIRECTIONS = { -1 => :down, 0 => :flat, 1 => :up }.freeze

  def brotherhood_trend(count, last_week)
    return if last_week.zero?

    percent = ((count - last_week) * 100.0 / last_week).round
    direction = TREND_DIRECTIONS.fetch(percent <=> 0)
    tag.span(class: "brotherhood-week__trend brotherhood-week__trend--#{direction}") do
      safe_join([ tag.span(t("grand_inventories.week.trend.#{direction}.shown", percent: percent.abs), aria: { hidden: true }),
        tag.span(t("grand_inventories.week.trend.#{direction}.spoken", percent: percent.abs), class: "visually-hidden") ])
    end
  end
end
