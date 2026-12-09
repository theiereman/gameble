module Game
  module Market
    module AltSignals
      module OneWayTrades
        OFFERED = "COALESCE(SUM(game_trade_items.quantity) FILTER (WHERE game_trade_items.side = 'offer'), 0)".freeze
        REQUESTED = "COALESCE(SUM(game_trade_items.quantity) FILTER (WHERE game_trade_items.side = 'request'), 0)".freeze

        SETTLED_STAKES = <<~SQL.squish.freeze
          SELECT loser.player_id, winner.player_id, SUM(stake.quantity)
          FROM game_duels duel
          JOIN game_trades trade ON trade.id = duel.trade_id AND trade.status = 'duelled' AND trade.closed_at BETWEEN :since AND :until
          JOIN game_duel_seats winner ON winner.duel_id = duel.id AND winner.role = duel.result
          JOIN game_duel_seats loser ON loser.duel_id = duel.id AND loser.role <> duel.result
          JOIN game_duel_stakes stake ON stake.duel_id = duel.id AND stake.side = loser.role
          WHERE duel.state = 'finished' AND duel.result <> 'draw' AND winner.player_id IS NOT NULL AND loser.player_id IS NOT NULL
          GROUP BY duel.id, loser.player_id, winner.player_id
        SQL

        def self.call(now:)
          one_way = accepted_trades(now) + settled_stakes(now)
          one_way.group_by(&:first).filter_map { |pair, group| detected(pair, group) }
        end

        def self.accepted_trades(now)
          trades = Trade.where(status: "accepted", closed_at: (now - ONE_WAY_WINDOW_DAYS.days)..now).joins(:items)
            .group("game_trades.id", "game_trades.proposer_id", "game_trades.recipient_id")
            .pluck("game_trades.proposer_id", "game_trades.recipient_id", Arel.sql(OFFERED), Arel.sql(REQUESTED))
          trades.filter_map { giving(*it) }
        end

        def self.settled_stakes(now)
          sql = Trade.sanitize_sql_array([ SETTLED_STAKES, { since: now - ONE_WAY_WINDOW_DAYS.days, until: now } ])
          Trade.connection.select_rows(sql).map { |loser_id, winner_id, quantity| [ [ loser_id, winner_id ], quantity, 0 ] }
        end

        def self.giving(proposer_id, recipient_id, offered, requested)
          return [ [ proposer_id, recipient_id ], offered, requested ] if offered.positive? && offered >= requested * ONE_WAY_COPIES_RATIO
          [ [ recipient_id, proposer_id ], requested, offered ] if requested.positive? && requested >= offered * ONE_WAY_COPIES_RATIO
        end

        def self.detected(pair, one_way)
          return if one_way.size < ONE_WAY_TRADES_REQUIRED

          Detected.new(account_id: pair.first, signal: "one_way_trades", other_account_id: pair.last,
            facts: { "trades" => one_way.size, "given" => one_way.sum { it[1] }, "received" => one_way.sum { it[2] } })
        end

        private_class_method :accepted_trades, :settled_stakes, :giving, :detected
      end
    end
  end
end
