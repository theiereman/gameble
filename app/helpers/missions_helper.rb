module MissionsHelper
  def mission_name(key, target) = t("missions.names.#{key}", target: number_with_delimiter(target))

  def mission_state(line)
    return :collected if line.collected?

    line.finished? ? :to_collect : :counting
  end

  def collected_arc_data(line, bank) = { mission_line: line, bonus_arc_collected: "", bonus_arc_bank: bank_changed_json(bank) }

  def missions_seconds_left(ends_at) = [ (ends_at - Time.current).ceil, 0 ].max

  def missions_clock_data(ends_at, refreshes:)
    seconds = missions_seconds_left(ends_at)
    clock = clock_data(seconds).merge(listing_clock_ended_template_value: t("markets.time_left.under"))
    refreshes ? clock.merge(controller: "countdown listing-clock", countdown_seconds_value: seconds) : clock
  end

  def mission_period_date(date) = l(date, format: date.day == 1 ? :long_day_first : :long_day)

  def mission_share(share) = share ? number_to_percentage(share, precision: 0) : t("back_office.missions.no_share")
end
