module OwnMetricsHelper
  GAUGE_WIDTH = 300
  GAUGE_MARGIN = 1.15
  GAUGE_LABEL_GAP = 4
  EVOLUTION_WIDTH = 360
  EVOLUTION_HEIGHT = 120
  EVOLUTION_PADDING = 12
  EVOLUTION_GRID = [ 0, 25, 50, 75, 99 ].freeze
  MARK_RADIUS = 5
  RACE_BAR_WIDTH = 100

  Gauge = Data.define(:fill, :current, :target, :rise_from, :rise_width)
  Tick = Data.define(:x, :label_x, :anchor, :text)
  Step = Data.define(:state, :label, :spoken)
  Line = Data.define(:service, :focus, :runs, :dots)
  MarkGlyph = Data.define(:kind, :points, :text)

  def metrics_gauge(value, current, target, rise)
    scale = [ value, target ].max * GAUGE_MARGIN
    at = ->(amount) { (GAUGE_WIDTH * amount / scale).round(1) }
    rise_from = at.call([ target - rise, 0 ].max) if rise&.positive?
    Gauge.new(at.call(value), (gauge_tick(at.call(current), current) if current), gauge_tick(at.call(target), target), rise_from, ((at.call(target) - rise_from).round(1) if rise_from))
  end

  def metrics_gauge_text(value, target) = t("own_metrics.gauge_text", value: number_with_delimiter(value), target: number_with_delimiter(target))

  def metrics_status(condition)
    condition.met? ? t("own_metrics.status.met") : t("own_metrics.status.missing", missing: number_with_delimiter(condition.missing))
  end

  def metrics_rise(rise)
    t("own_metrics.rise_html", rise: number_with_delimiter(rise), weeks: Game::OwnMetrics::Conditions::RISE_WEEKS) if rise&.positive?
  end

  def metrics_condition_partial(condition) = "public_profiles/metrics_#{condition.class.name.demodulize.underscore}"

  def metrics_day(day) = l(day, format: day.day == 1 ? :long_day_first : :long_day)

  def metrics_post(metrics)
    title = if metrics.seat_held then Game::WornTitle::Seat.new(metrics.service)
    elsif metrics.grade > 1 then Game::WornTitle::Post.new(metrics.service, metrics.grade)
    end
    title ? profile_title_text(title) : t("service_stars.no_post")
  end

  def metrics_next_post(metrics) = profile_title_text(Game::WornTitle::Post.new(metrics.service, metrics.next_grade))

  def metrics_steps(metrics)
    top = Game::Services::GRADES.last.grade
    steps = (1..top).map do |grade|
      state = grade < metrics.grade ? :reached : (grade == metrics.grade ? :current : :upcoming)
      Step.new(state, grade.to_s, t("own_metrics.career.step.#{state}", grade:))
    end
    steps << Step.new(metrics.seat_held ? :seat_held : :seat, t("own_metrics.career.seat_label"), t("own_metrics.career.step.#{metrics.seat_held ? :seat_held : :seat}"))
  end

  def metrics_mutation_progress(mutation)
    t("own_metrics.mutation.progress", figure: service_star_figure(mutation), threshold: number_with_delimiter(mutation.threshold), grade: mutation.grade)
  end

  def race_name(entry)
    return t("own_metrics.race.you") if entry.me

    (Accounts::PersonaName.clean(entry.player.persona_name) if entry.shown) || t("feeds.show.nameless")
  end

  def race_amount(service, amount) = t("service_stars.figures.#{service}", count: amount, figure: number_with_delimiter(amount))

  def race_bar_width(race, entry) = (RACE_BAR_WIDTH * entry.figure / race.entries.first.figure.to_f).round(1)

  def race_gap_lines(race)
    return [] unless race.state == :running
    return [ t("own_metrics.race.alone") ] if race.entries.one?

    [ (race_gap_line(:ahead, race, race.entries.first, race.ahead_gap) if race.ahead_gap),
      (race_gap_line(:behind, race, race.entries.last, race.behind_gap) if race.behind_gap) ].compact
  end

  def evolution_lines(chart, focus_service)
    count = chart.weeks.size
    lines = chart.series.map do |service, percentiles|
      points = percentiles.each_with_index.map { |percentile, index| [ evolution_x(index, count), evolution_y(percentile) ] if percentile }
      runs = points.chunk_while { |first, second| first && second }.reject { it.first.nil? }
      Line.new(service, service == focus_service, runs.select { it.size > 1 }.map { |run| run.map { |point| point.join(",") }.join(" ") }, runs.select { it.size == 1 }.flatten(1))
    end
    lines.sort_by { it.focus ? 1 : 0 }
  end

  def evolution_grid = EVOLUTION_GRID.map { evolution_y(it) }

  def evolution_mark(mark, chart)
    index = chart.weeks.index(mark.week_start)
    percentile = chart.series.fetch(mark.service)[index]
    x = evolution_x(index, chart.weeks.size)
    y = percentile ? evolution_y(percentile) : EVOLUTION_PADDING
    MarkGlyph.new(mark.kind, evolution_glyph(mark.kind, x, y), evolution_mark_text(mark))
  end

  def evolution_glyph(kind, x = 0, y = 0)
    corners = kind == :feat ? [ [ 0, -1 ], [ 1, 0 ], [ 0, 1 ], [ -1, 0 ] ] : [ [ 0, -1 ], [ 1, 0.8 ], [ -1, 0.8 ] ]
    corners.map { |dx, dy| "#{(x + dx * MARK_RADIUS).to_f.round(1)},#{(y + dy * MARK_RADIUS).to_f.round(1)}" }.join(" ")
  end

  def evolution_mark_text(mark)
    week = t("own_metrics.evolution.week_of", date: metrics_day(mark.week_start))
    what = mark.kind == :feat ? t("own_metrics.evolution.feat", name: t("achievements.names.#{Game::Services::FEATS.fetch(mark.service)}")) :
      t("own_metrics.evolution.promotion", post: profile_title_text(Game::WornTitle::Post.new(mark.service, mark.grade)))
    "#{week} : #{what}"
  end

  def evolution_sentence(chart)
    parts = chart.series.filter_map do |service, percentiles|
      shares = percentiles.compact.map { 100 - it }
      t("own_metrics.evolution.sentence_part", service: t("service_stars.services.#{service}"), first: shares.first, last: shares.last) if shares.any?
    end
    t("own_metrics.evolution.sentence", parts: parts.join(", "))
  end

  private

  def race_gap_line(key, race, entry, gap)
    return t("own_metrics.race.tied_#{key}", name: race_name(entry)) if gap.zero?

    t("own_metrics.race.#{key}", name: race_name(entry), gap: race_amount(race.service, gap))
  end

  def gauge_tick(x, amount)
    anchor = x > GAUGE_WIDTH / 2 ? "end" : "start"
    Tick.new(x, (anchor == "end" ? x - GAUGE_LABEL_GAP : x + GAUGE_LABEL_GAP).round(1), anchor, number_with_delimiter(amount))
  end

  def evolution_x(index, count)
    return EVOLUTION_WIDTH / 2.0 if count == 1

    (EVOLUTION_PADDING + (EVOLUTION_WIDTH - 2 * EVOLUTION_PADDING) * index / (count - 1.0)).round(1)
  end

  def evolution_y(percentile) = (EVOLUTION_PADDING + (EVOLUTION_HEIGHT - 2 * EVOLUTION_PADDING) * (99 - percentile) / 99.0).round(1)
end
