module TradeDuelsHelper
  def trade_duelled_labels(row, name)
    return [ t("trades.side.you_won"), t("trades.side.you_keep") ] if row.outcome == "won"

    [ t("trades.side.friend_keeps", name:), t("trades.side.you_lost") ]
  end

  def trade_row_when(row)
    case row.state
    when :duel_received, :duel_sent then t("trades.row.duel_proposed", count: trade_days_left(row))
    when :in_duel then row.duel&.your_turn ? t("trades.row.duel_your_turn") : t("trades.row.duel_their_turn", name: friend_name(row.friend))
    else row.open? ? t("trades.row.expires", count: trade_days_left(row)) : trade_outcome_age(row)
    end
  end

  def trade_duel_time_left(duel) = distance_of_time_in_words(Time.current, duel.deadline)

  def trade_stake_count(row) = (row.friend_side + row.own_side).sum(&:quantity)
end
