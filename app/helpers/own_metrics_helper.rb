module OwnMetricsHelper
  GAUGE_WIDTH = 100

  Step = Data.define(:state, :label, :spoken)

  def metrics_fill(value, target) = target.positive? ? (GAUGE_WIDTH * [ value.fdiv(target), 1 ].min).round(1) : GAUGE_WIDTH

  def metrics_gauge_text(value, target) = t("own_metrics.gauge_text", value: number_with_delimiter(value), target: number_with_delimiter(target))

  def metrics_condition_name(condition)
    case condition
    when Game::OwnMetrics::Conditions::Figure then t("own_metrics.figure.#{condition.service}")
    when Game::OwnMetrics::Conditions::Days then t("own_metrics.days.title")
    else t("achievements.names.#{condition.achievement}")
    end
  end

  def metrics_status(condition)
    return t("own_metrics.status.met") if condition.met?

    t("own_metrics.status.missing.#{condition.unit}", count: condition.missing, number: number_with_delimiter(condition.missing))
  end

  def metrics_post(metrics)
    title = if metrics.service.nil? then nil
    elsif metrics.seat_held then Game::WornTitle::Seat.new(metrics.service)
    elsif metrics.grade > 1 then Game::WornTitle::Post.new(metrics.service, metrics.grade)
    end
    title ? profile_title_text(title) : t("grand_inventories.org_chart.place.no_post")
  end

  def metrics_next_post(metrics) = profile_title_text(Game::WornTitle::Post.new(metrics.service, metrics.next_grade))

  def metrics_place_path(metrics)
    grand_inventory_path(tab: "chart", anchor: (metrics.service ? "org-service-#{metrics.service}" : nil))
  end

  def metrics_rank(metrics) = metrics.rank ? t("grand_inventories.org_chart.race.rank", count: metrics.rank) : t("grand_inventories.org_chart.race.no_rank")

  def metrics_steps(metrics)
    top = Game::Services::GRADES.last.grade
    steps = (1..top).map do |grade|
      state = grade < metrics.grade ? :reached : (grade == metrics.grade ? :current : :upcoming)
      Step.new(state, grade.to_s, t("own_metrics.career.step.#{state}", grade:))
    end
    seat = metrics.seat_held ? :seat_held : :seat
    steps << Step.new(seat, t("own_metrics.career.seat_label"), t("own_metrics.career.step.#{seat}"))
  end

  def race_amount(service, amount) = t("service_stars.figures.#{service}", count: amount, figure: number_with_delimiter(amount))
end
