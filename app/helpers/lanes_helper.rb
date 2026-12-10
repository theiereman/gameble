module LanesHelper
  JOURNAL_PLACES = 3

  def lanes_journal_places(faces) = Array.new(JOURNAL_PLACES) { faces[it] }

  def lanes_journal_sentence(row, name)
    t("duels.lanes.journal.row", number: row.number,
      mine: lanes_journal_side(:mine, row.mine, name), mine_points: t("duels.lanes.journal.points", points: row.mine_points),
      theirs: lanes_journal_side(:theirs, row.theirs, name), theirs_points: t("duels.lanes.journal.points", points: row.theirs_points))
  end

  def lanes_result_sentence(turn, name)
    row = turn.row
    t("duels.lanes.result.turn", number: row.number,
      mine: lanes_journal_side(:mine, row.mine, name), mine_points: t("duels.lanes.journal.points", points: row.mine_points),
      theirs: lanes_journal_side(:theirs, row.theirs, name), theirs_points: t("duels.lanes.journal.points", points: row.theirs_points),
      mine_score: turn.mine_score, theirs_score: turn.theirs_score)
  end

  private
    def lanes_journal_side(side, faces, name)
      return side == :mine ? t("duels.lanes.journal.mine_none") : t("duels.lanes.journal.theirs_none", name:) if faces.empty?

      conjunction = t("duels.lanes.journal.and")
      cards = faces.map { it.card.title }.to_sentence(words_connector: ", ", two_words_connector: conjunction, last_word_connector: conjunction)
      side == :mine ? t("duels.lanes.journal.mine_placed", cards:) : t("duels.lanes.journal.theirs_placed", name:, cards:)
    end
end
