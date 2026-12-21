module WarsHelper
  BAR_SEGMENTS = 20
  BAR_UNIT_LIMIT = 40

  def war_time_left(war, now: Time.current)
    left = [ war.ends_at - now, 0 ].max
    days = (left / 1.day).floor
    return [ t("wars.time_left.days", count: days), t("wars.time_left.days_spoken", count: days) ] if days >= 1

    hours = [ (left / 1.hour).ceil, 1 ].max
    [ t("wars.time_left.hours", count: hours), t("wars.time_left.hours_spoken", count: hours) ]
  end

  def war_time_text(board)
    board.settling? ? [ t("wars.settling_short"), t("wars.settling_spoken") ] : war_time_left(board.war)
  end

  def war_front_label(kind) = t("wars.fronts.#{kind}")

  def war_figure(count) = number_with_delimiter(count.to_i)

  def war_spoken_front(front, board, state:)
    t("wars.front_spoken_state", front: t("wars.counters.#{front.kind}.short_label"), state: t("wars.states.#{state}"), ours: war_figure(front.ours), theirs: war_figure(front.theirs),
      opponent: squad_name(board.theirs.squad))
  end

  def war_front_state(front) = front.won? ? :won : (front.lost? ? :lost : :tied)

  def war_bar_segments(ours, theirs)
    total = ours.to_i + theirs.to_i
    return [ total, ours.to_i ] if total <= BAR_UNIT_LIMIT
    return [ BAR_SEGMENTS, ours.zero? ? 0 : BAR_SEGMENTS ] if ours.zero? || theirs.zero?

    [ BAR_SEGMENTS, (ours * BAR_SEGMENTS.to_f / total).round.clamp(1, BAR_SEGMENTS - 1) ]
  end

  def war_unpaired_line(reason) = reason == :ineligible ? t("wars.unpaired.ineligible") : t("wars.unpaired.no_opponent")
end
