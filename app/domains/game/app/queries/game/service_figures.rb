module Game
  module ServiceFigures
    BRANCHES = {
      "archives" => [ "SELECT 'archives', player_id, 1, reached_at FROM game_set_tiers WHERE tier = 'complete'" ],
      "bourse" => [ "SELECT 'bourse', player_id, ABS(available_delta + committed_delta), created_at FROM game_market_ledger_entries " \
        "WHERE kind IN ('sale', 'purchase', 'mint') AND available_delta + committed_delta <> 0" ],
      "exchanges" => [ "SELECT 'exchanges', proposer_id, 1, closed_at FROM game_trades WHERE status = 'accepted'",
        "SELECT 'exchanges', recipient_id, 1, closed_at FROM game_trades WHERE status = 'accepted'" ],
      "exploration" => [ "SELECT 'exploration', player_id, 1, discovered_at FROM game_first_discoveries" ],
      "strategy" => [ "SELECT 'strategy', game_duel_seats.player_id, 1, game_duels.ended_at FROM game_duel_seats " \
        "JOIN game_duels ON game_duels.id = game_duel_seats.duel_id AND game_duels.state = 'finished' AND NOT game_duels.practice" ]
    }.freeze

    def self.counted(services = Services::KEYS) = BRANCHES.values_at(*services).flatten.join(" UNION ALL ")
  end
end
