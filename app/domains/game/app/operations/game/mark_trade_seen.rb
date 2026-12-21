module Game
  # Notes that a player opened one of their trades, so its answer leaves their bell.
  class MarkTradeSeen < Operation
    include TradeSteps

    def call(player:, trade_token:, now: Time.current)
      player = step require_player(player)

      transaction do
        trade = step find_trade_by_token(player, trade_token)
        step write(player, trade, now)
        step publish(TradeSeen.new(data: { player_id: player.id, trade_id: trade.id }), stream_name: stream_name(player.id))
        trade
      end
    end

    private

    def write(player, trade, now)
      TradeView.upsert({ player_id: player.id, trade_id: trade.id, seen_at: now }, unique_by: %i[player_id trade_id],
        on_duplicate: Arel.sql("seen_at = GREATEST(game_trade_views.seen_at, EXCLUDED.seen_at), updated_at = EXCLUDED.updated_at"))
      Success()
    end
  end
end
