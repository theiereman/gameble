module TradeDuelsHelper
  def trade_duelled_labels(row, name)
    return [ t("trades.side.you_won"), t("trades.side.you_keep") ] if row.outcome == "won"

    [ t("trades.side.friend_keeps", name:), t("trades.side.you_lost") ]
  end

  def trade_row_when(row)
    case row.state
    when :duel_received, :duel_sent then t("trades.row.duel_proposed", count: trade_days_left(row))
    when :in_duel then trade_row_turn(row)
    else row.open? ? t("trades.row.expires", count: trade_days_left(row)) : trade_outcome_age(row)
    end
  end

  def trade_row_turn(row)
    return t("trades.duel.running", name: friend_name(row.friend)) if row.duel&.lanes?

    row.duel&.your_turn ? t("trades.row.duel_your_turn") : t("trades.row.duel_their_turn", name: friend_name(row.friend))
  end

  def trade_duel_time_left(duel, now: Time.current)
    seconds = [ duel.deadline - now, 0 ].max
    if seconds > 2.days then t("trades.board.days", count: (seconds / 1.day).ceil)
    elsif seconds > 1.hour then t("trades.duel.hours_left", count: (seconds / 1.hour).ceil)
    else t("trades.duel.minutes_left", count: [ (seconds / 1.minute).ceil, 1 ].max)
    end
  end

  def trade_stake_count(row) = (row.friend_side + row.own_side).sum(&:quantity)
end
