module FortuneCurveHelper
  CURVE_STEPS = 100
  CURVE_SMOOTHING = 1.6
  CURVE_HEADROOM = 28

  Curve = Data.define(:parts, :floor, :marker)
  CurvePart = Data.define(:line, :area, :privileged)

  def fortune_curve(distribution, floor:, index:)
    peak = (0..CURVE_STEPS).map { curve_density(distribution.counts, -Game::FortuneScale::LIMIT + it * 2.0 * Game::FortuneScale::LIMIT / CURVE_STEPS) }.max
    height = ->(value) { (100 - (peak.positive? ? curve_density(distribution.counts, value) / peak * (100 - CURVE_HEADROOM) : 0)).round(2) }
    limit = Game::FortuneScale::LIMIT
    spans = floor ? [ [ -limit, floor, false ], [ floor, limit, true ] ] : [ [ -limit, limit, false ] ]

    Curve.new(parts: spans.map { |from, to, privileged| curve_part(from, to, privileged, height) },
      floor: floor && curve_x(floor), marker: index && [ curve_x(index), height.call(index) ])
  end

  private
    def curve_x(value) = ((value + Game::FortuneScale::LIMIT) * 50.0 / Game::FortuneScale::LIMIT).round(2)

    def curve_density(counts, value)
      band = (value + Game::FortuneScale::LIMIT) * (counts.size - 1) / (2.0 * Game::FortuneScale::LIMIT)
      counts.each_with_index.sum { |count, at| count * Math.exp(-(((band - at) / CURVE_SMOOTHING)**2) / 2) }
    end

    def curve_part(from, to, privileged, height)
      steps = [ ((to - from) * CURVE_STEPS / (2.0 * Game::FortuneScale::LIMIT)).ceil, 1 ].max
      line = (0..steps).map do |step|
        value = from + (to - from) * step / steps.to_f
        "#{(curve_x(value) * 10).round(1)},#{height.call(value)}"
      end.join(" ")
      CurvePart.new(line:, area: "#{(curve_x(from) * 10).round(1)},100 #{line} #{(curve_x(to) * 10).round(1)},100", privileged:)
    end
end
