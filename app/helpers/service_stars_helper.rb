module ServiceStarsHelper
  SERVICE_STAR_SHEET_ID = "service-star-sheet".freeze
  RADAR_CENTRE = 150
  RADAR_RADIUS = 104
  RADAR_RINGS = [ 25, 50, 75, 100 ].freeze
  RADAR_LABEL_RADIUS = 126
  RADAR_LABEL_DROP_BELOW = 10
  RADAR_LABEL_DROP_ABOVE = 4

  RadarLabel = Data.define(:x, :y, :anchor)

  def radar_point(index, percent) = radar_xy(index, RADAR_RADIUS * percent / 100.0)

  def radar_polygon(percents)
    percents.each_with_index.map { |percent, index| radar_point(index, percent).join(",") }.join(" ")
  end

  def radar_rings
    RADAR_RINGS.map { |ring| radar_polygon([ ring ] * Game::Services::KEYS.size) }
  end

  def radar_label(index)
    angle = radar_angle(index)
    x, y = radar_xy(index, RADAR_LABEL_RADIUS)
    sine = Math.sin(angle).round(3)
    anchor = if sine.zero? then "middle" elsif sine.positive? then "start" else "end" end
    RadarLabel.new(x, (y + (Math.cos(angle).negative? ? RADAR_LABEL_DROP_BELOW : RADAR_LABEL_DROP_ABOVE)).round(1), anchor)
  end

  def service_star_heading(star)
    star.title ? profile_title_text(star.title) : t("service_stars.no_post")
  end

  def service_star_post(row)
    row.grade ? profile_title_text(Game::WornTitle::Post.new(row.service, row.grade)) : t("service_stars.no_post")
  end

  def service_star_figure(row)
    t("service_stars.figures.#{row.service}", count: row.figure, figure: number_with_delimiter(row.figure))
  end

  def service_star_share(row) = t("service_stars.top", share: 100 - row.percentile)

  def service_star_sentence(star)
    star.rows.map { |row| t("service_stars.radar_part", service: t("service_stars.services.#{row.service}"), share: 100 - row.percentile) }.join(", ")
  end

  private

  def radar_angle(index) = 2 * Math::PI * index / Game::Services::KEYS.size

  def radar_xy(index, reach)
    angle = radar_angle(index)
    [ (RADAR_CENTRE + reach * Math.sin(angle)).round(1), (RADAR_CENTRE - reach * Math.cos(angle)).round(1) ]
  end
end
