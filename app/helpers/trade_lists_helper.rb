module TradeListsHelper
  def trade_digest(threads, row)
    threads.fetch(row.id, Game::Conversations::TradeThreadDigests::NONE)
  end

  def trade_row_status(row)
    case row.state
    when :yours then t("trades.row.status", state: t("trades.row.your_answer"), when: trade_row_when(row))
    when :theirs then t("trades.row.status", state: t("trades.row.their_answer", name: friend_name(row.friend)), when: trade_row_when(row))
    else trade_row_when(row).upcase_first
    end
  end

  def trade_unread_words(digest)
    t("trades.row.unread", count: digest.unread) if digest.unread.positive?
  end

  def trade_rail_label(row, digest)
    [ friend_name(row.friend), trade_row_status(row), trade_unread_words(digest) ].compact.join(", ")
  end

  def trade_rail_tip(row)
    t("trades.rail.tip", name: friend_name(row.friend), status: trade_row_status(row))
  end

  def trade_last_line(row, digest)
    last = digest.last or return t("trades.row.no_message")

    text = truncate(last.body, length: 100, omission: "…")
    last.own ? t("trades.row.last_own", text:) : t("trades.thread.announcement", name: friend_name(row.friend), text:)
  end

  def trade_new_label(suggestions)
    count = suggestions.suggestions.size
    count.zero? ? t("trades.list.new") : t("trades.list.new_suggested", count:)
  end

  def trade_suggestion_pill(suggestions)
    count = suggestions.suggestions.size
    tag.span(number_with_delimiter(count), class: "trades-pill", aria: { hidden: true }) if count.positive?
  end
end
