module Game
  # Per trade accepted in a period, what each side offered and asked in copies: [proposer_id, recipient_id, offered, requested].
  module AcceptedTradeBalances
    OFFERED = "COALESCE(SUM(game_trade_items.quantity) FILTER (WHERE game_trade_items.side = 'offer'), 0)".freeze
    REQUESTED = "COALESCE(SUM(game_trade_items.quantity) FILTER (WHERE game_trade_items.side = 'request'), 0)".freeze

    def self.call(period)
      Trade.where(status: "accepted", closed_at: period).joins(:items)
        .group("game_trades.id", "game_trades.proposer_id", "game_trades.recipient_id")
        .pluck("game_trades.proposer_id", "game_trades.recipient_id", Arel.sql(OFFERED), Arel.sql(REQUESTED))
    end
  end
end
