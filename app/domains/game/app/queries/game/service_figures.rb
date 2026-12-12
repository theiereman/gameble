module Game
  module ServiceFigures
    BRANCHES = {
      "archives" => [ "SELECT 'archives', player_id, 1, reached_at FROM game_set_tiers WHERE tier = 'complete'" ],
      "exchanges" => [ "SELECT 'exchanges', proposer_id, 1, closed_at FROM game_trades WHERE status = 'accepted'",
        "SELECT 'exchanges', recipient_id, 1, closed_at FROM game_trades WHERE status = 'accepted'" ],
      "exploration" => [ "SELECT 'exploration', player_id, 1, discovered_at FROM game_first_discoveries" ],
      "strategy" => [ "SELECT 'strategy', game_duel_seats.player_id, 1, game_duels.ended_at FROM game_duel_seats " \
        "JOIN game_duels ON game_duels.id = game_duel_seats.duel_id AND game_duels.state = 'finished' AND game_duels.mode <> 'practice'" ]
    }.freeze

    def self.counted(services = Services::KEYS)
      services.flat_map { it == "bourse" ? [ bourse ] : BRANCHES.fetch(it) }.join(" UNION ALL ")
    end

    def self.bourse
      "SELECT 'bourse', movements.player_id, movements.amount, movements.counted_at FROM (#{MarketPort.picoin_movements.to_sql}) AS movements"
    end
    private_class_method :bourse
  end
end
