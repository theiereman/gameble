module LuckChartHelper
  BELL_HEIGHT = 85
  BELL_HEADROOM = 19
  BELL_STEPS = 80

  def luck_share_of(value, scale) = (value.fdiv(scale) * 100).clamp(0, 100).round(1)

  def luck_bar(value, scale:, tone:)
    tag.svg(class: "luck-bar luck-bar--#{tone}", aria: { hidden: true }, focusable: "false") do
      tag.rect(width: "#{luck_share_of(value, scale)}%", height: "100%")
    end
  end

  def luck_gauge(index)
    half = index.abs.fdiv(Game::FortuneScale::LIMIT) * 50
    tag.svg(class: class_names("luck-bar", "luck-bar--gauge", fortune_index_tone(index)), aria: { hidden: true }, focusable: "false") do
      tag.rect(x: "#{(index.negative? ? 50 - half : 50).round(1)}%", width: "#{half.round(1)}%", height: "100%") +
        tag.line(x1: "50%", x2: "50%", y1: "0", y2: "100%")
    end
  end

  def luck_bell_scale(breakdown)
    reach = [ breakdown.spread * 3, breakdown.difference.abs * 1.2 ].max
    from = breakdown.expected - reach
    ->(value) { ((value - from) * 100 / (reach * 2)).round(2) }
  end

  def luck_bell_points(breakdown, at)
    reach = [ breakdown.spread * 3, breakdown.difference.abs * 1.2 ].max
    (0..BELL_STEPS).map do |step|
      value = breakdown.expected - reach + reach * 2 * step / BELL_STEPS
      height = Math.exp(-(((value - breakdown.expected) / breakdown.spread)**2) / 2)
      "#{at.call(value) * 10},#{(BELL_HEIGHT - (BELL_HEIGHT - BELL_HEADROOM) * height).round(1)}"
    end.join(" ")
  end

  def luck_points(value, precision: 1)
    number_with_precision(value, precision:, delimiter: t("number.format.delimiter"), strip_insignificant_zeros: true)
  end

  def luck_pack_note(line)
    return t("fortunes.breakdown.varying_note") unless line.odds

    terms = line.card_chances.map { |chance, _tier, points| "#{luck_points(chance, precision: 2)} % × #{points}" }.join(" + ")
    note = line.guaranteed_tier ? "guaranteed_note" : "average_note"
    rarity = line.guaranteed_tier && t("catalog.rarity.#{Catalog::Rarity::TIERS.fetch(line.guaranteed_tier)}")
    t("fortunes.breakdown.#{note}", size: line.size, terms:, rarity:, points: luck_points(line.each, precision: 2))
  end
end
