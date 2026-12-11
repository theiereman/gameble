module DuelsHelper
  def duel_player_name(player, supporters: nil)
    return tag.span(t("player_name.anonymous"), class: "player-name player-name--anonymous") if player.nil?

    render PlayerNameComponent.new(player:, viewer: nil, linked: false, supporters:)
  end

  def duel_plain_name(player)
    return t("player_name.anonymous") if player.nil? || player.removed?

    Accounts::PersonaName.clean(player.persona_name) || t("shell.player.fallback_name")
  end

  def duel_card_bars(card)
    levels = Game::DuelRules::STATS.filter_map { |stat| (percentile = card.stat(stat).percentile) && [ stat, percentile.round.clamp(0, 99) ] }
    trump = levels.max_by { |_, level| (level - 50).abs }&.first
    levels.map { |stat, level| DeckEditorHelper::StatBar.new(stat:, value: level, tier: deck_stat_tier(level), trump: stat == trump) }
  end

  Reading = Data.define(:name, :value)

  def duel_card_profile(card, stat) = Reading.new(name: stat, value: card.stat(stat).value)

  def duel_card_value(card, stat)
    profile = duel_card_profile(card, stat)
    profile.value.nil? ? t("duel_stats.no_value") : duel_stat_value(profile)
  end

  def duel_direction(stat, direction) = t("duel_stats.directions.#{stat}.#{direction}")

  def duel_direction_inline(stat, direction)
    words = duel_direction(stat, direction)
    t("duels.board.directions_lowercase") ? words.downcase_first : words
  end

  def duel_points(margin) = number_with_precision(margin.abs, precision: 1, strip_insignificant_zeros: true)

  def duel_card_name(screen, card) = t("duels.board.card_name", title: screen.title(card), year: screen.card_view(card).year)

  def duel_round_line(screen, reveal)
    caller = reveal.called ? screen.viewer : screen.opponent
    t("duels.board.round_line", number: reveal.number, name: duel_plain_name(caller), direction: duel_direction_inline(reveal.stat, reveal.direction),
      card: duel_card_name(screen, reveal.caller_card), other_card: duel_card_name(screen, reveal.answer_card),
      outcome: t("duels.board.outcome.#{reveal.outcome}"))
  end

  def duel_result_spoken(screen)
    spoken = duel_result_line_spoken(screen)
    screen.decided_on_margin? ? spoken + t("duels.board.result_margin", margin: duel_points(screen.margin_gap)) : spoken
  end

  def duel_record_figure(kind, count)
    t("duels.record.#{kind}_html", count:, figure: tag.span(count, class: "duel-record__figure"))
  end

  def head_to_head_line(record, friend)
    t("duels.record.head_to_head", mine: record.wins, theirs: record.losses, name: friend_name(friend))
  end

  def seum_line(gauge, friend)
    t("duels.seum.line", mine: gauge.mine, theirs: gauge.theirs, name: friend_name(friend))
  end

  def duel_history_spoken(row)
    name = duel_plain_name(row.opponent)
    case row.ending
    when :points then t("duels.lanes.result.spoken_points.#{row.outcome}", name:, mine: row.score, theirs: row.opponent_score)
    when :absence
      row.outcome == :win ? t("duels.history.spoken_forfeit_win", name:) : t("duels.history.spoken.#{row.outcome}", name:)
    else t("duels.history.spoken.#{row.outcome}", name:)
    end
  end

  def duel_record_total(record) = record.wins + record.losses + record.draws

  def duel_win_rate(record)
    total = duel_record_total(record)
    total.zero? ? 0 : (record.wins * 100.0 / total).round
  end

  RECORD_SEGMENTS = 60

  # The record's thin bar: each segment the outcome it stands for, shared out by largest remainder.
  def duel_record_segments(record)
    total = duel_record_total(record)
    return [ :none ] * RECORD_SEGMENTS if total.zero?

    shares = { wins: record.wins, losses: record.losses, draws: record.draws }.transform_values { it * RECORD_SEGMENTS.quo(total) }
    sizes = shares.transform_values(&:floor)
    ranked = shares.each_with_index.sort_by { |(_, share), index| [ -(share % 1), index ] }.map(&:first)
    ranked.first(RECORD_SEGMENTS - sizes.values.sum).each { |kind, _| sizes[kind] += 1 }
    sizes.flat_map { |kind, size| [ kind ] * size }
  end

  def deck_row_stats(stats)
    { hit: number_to_percentage(stats.hit * 100, precision: 0), damage: number_with_precision(stats.damage, precision: 1),
      dodge: number_to_percentage(stats.dodge * 100, precision: 0), defence: number_with_precision(stats.defence, precision: 1) }
  end

  def duel_result_line_spoken(row)
    t("duels.board.result_spoken.#{row.outcome}", name: duel_plain_name(row.opponent), score: row.score, other_score: row.other_score)
  end
end
