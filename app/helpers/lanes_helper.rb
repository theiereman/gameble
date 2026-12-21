module LanesHelper
  JOURNAL_PLACES = 3

  def lanes_journal_places(faces) = Array.new(JOURNAL_PLACES) { faces[it] }

  def lanes_journal_sentence(row, name)
    t("duels.lanes.journal.row", number: row.number,
      mine: lanes_journal_side(:mine, row.mine, name), mine_points: lanes_spoken(row.mine_points),
      theirs: lanes_journal_side(:theirs, row.theirs, name), theirs_points: lanes_spoken(row.theirs_points))
  end

  def lanes_result_sentence(turn, name, mine_name: nil)
    row = turn.row
    mine = mine_name ? lanes_journal_side(:theirs, row.mine, mine_name) : lanes_journal_side(:mine, row.mine, name)
    t("duels.lanes.result.#{mine_name ? "turn_watched" : "turn"}", number: row.number, mine_name:, name:,
      mine:, mine_points: lanes_spoken(row.mine_points),
      theirs: lanes_journal_side(:theirs, row.theirs, name), theirs_points: lanes_spoken(row.theirs_points),
      mine_score: turn.mine_score, theirs_score: turn.theirs_score)
  end

  def lanes_strike_sentence(strike, name)
    t("duels.lanes.result.decisive.#{strike.mine ? "mine" : "theirs"}", name:, number: strike.turn,
      lane: t("duels.lanes.lane.places.#{strike.lane}"), points: lanes_spoken(strike.points),
      cards: lanes_cards_in_words(strike.faces.map { it.card.title }))
  end

  def lanes_spoken(amount)
    return "0" if amount.zero?

    t("duels.lanes.spoken.#{amount.positive? ? "plus" : "minus"}", number: amount.abs)
  end

  def lanes_player_region(score) = t("duels.lanes.player.region", count: score)

  def lanes_opponent_region(name, score, ready: false)
    return t("duels.lanes.opponent.region_ready", name:, count: score) if ready

    t("duels.lanes.opponent.region", name:, count: score)
  end

  def lanes_turn_sentence(board, replay, name)
    mine, theirs = [ :mine_dealt, :theirs_dealt ].map { |side| replay.lanes.sum(&side) }
    parts = [
      t("duels.lanes.announcement.dealt", number: replay.number, mine: lanes_spoken(mine), name:, theirs: lanes_spoken(theirs)),
      t("duels.lanes.announcement.score", mine: replay.mine_score + mine, theirs: replay.theirs_score + theirs),
      lanes_out_part(replay),
      lanes_next_part(board, replay, name)
    ]
    "#{parts.compact.join(t("duels.lanes.announcement.separator"))}."
  end

  private
    def lanes_out_part(replay)
      out = replay.lanes.flat_map { it.mine + it.theirs }.select(&:out?).map { it.face.card.title }
      return if out.empty?

      t("duels.lanes.announcement.out", count: out.size, cards: lanes_cards_in_words(out))
    end

    def lanes_next_part(board, replay, name)
      if board.finished? && replay.number == board.replays.last.number
        result = board.result
        kind = result.on_points? ? "spoken_points" : "spoken"
        return t("duels.lanes.result.#{kind}.#{result.outcome}", name:, mine: result.score, theirs: result.opponent_score)
      end

      following = replay.number + 1
      t("duels.lanes.announcement.next", number: following, budget: Game::LanesRules.turn_budgets.fetch(following - 1))
    end

    def lanes_cards_in_words(titles)
      conjunction = t("duels.lanes.journal.and")
      titles.to_sentence(words_connector: ", ", two_words_connector: conjunction, last_word_connector: conjunction)
    end

    def lanes_journal_side(side, faces, name)
      return side == :mine ? t("duels.lanes.journal.mine_none") : t("duels.lanes.journal.theirs_none", name:) if faces.empty?

      cards = lanes_cards_in_words(faces.map { it.card.title })
      side == :mine ? t("duels.lanes.journal.mine_placed", cards:) : t("duels.lanes.journal.theirs_placed", name:, cards:)
    end
end
