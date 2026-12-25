module MissionsHelper
  def mission_name(key, target) = t("missions.names.#{key}", target: number_with_delimiter(target))

  def mission_state(line)
    return :collected if line.collected?

    line.finished? ? :to_collect : :counting
  end

  def missions_seconds_left(ends_at) = [ (ends_at - Time.current).ceil, 0 ].max

  def missions_clock_data(ends_at)
    seconds = missions_seconds_left(ends_at)
    clock_data(seconds).merge(controller: "countdown listing-clock", countdown_seconds_value: seconds,
      listing_clock_ended_template_value: t("markets.time_left.under"))
  end
end
