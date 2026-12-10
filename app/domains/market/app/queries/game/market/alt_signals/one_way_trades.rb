module Game
  module Market
    module AltSignals
      module OneWayTrades
        def self.call(now:)
          one_way = accepted_trades(now) + settled_stakes(now)
          one_way.group_by(&:first).filter_map { |pair, group| detected(pair, group) }
        end

        def self.accepted_trades(now)
          Game::AcceptedTradeBalances.call((now - ONE_WAY_WINDOW_DAYS.days)..now).filter_map { giving(*it) }
        end

        def self.settled_stakes(now)
          Game::SettledStakeTransfers.call((now - ONE_WAY_WINDOW_DAYS.days)..now).map { |loser_id, winner_id, quantity| [ [ loser_id, winner_id ], quantity, 0 ] }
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
