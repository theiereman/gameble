module Game
  module ServiceFigures
    BRANCHES = {
      "archives" => [ "SELECT 'archives', player_id, 1, reached_at FROM game_set_tiers WHERE tier = 'complete'" ],
      "exchanges" => [ "SELECT 'exchanges', proposer_id, 1, closed_at FROM game_trades WHERE status = 'accepted'",
        "SELECT 'exchanges', recipient_id, 1, closed_at FROM game_trades WHERE status = 'accepted'" ],
      "exploration" => [ "SELECT 'exploration', player_id, 1, discovered_at FROM game_first_discoveries" ],
      "strategy" => [ "SELECT 'strategy', seat.player_id, 1, duel.ended_at FROM #{DuelAchievementMetrics::FINISHED_DUEL} " \
        "WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND #{DuelAchievementMetrics::SINCE_THE_BETA}" ]
    }.freeze

    TOTALS = <<~SQL.squish.freeze
      WITH counted (service, player_id, amount, counted_at) AS (%<counted>s)
      SELECT service, SUM(amount)::bigint FROM counted
       WHERE counted_at >= COALESCE(:from, '-infinity'::timestamp) AND counted_at < :to
       GROUP BY service
    SQL

    def self.totals(from:, to:, services: Services::KEYS)
      sql = format(DailyBonusClaim.sanitize_sql_array([ TOTALS, { from:, to: } ]), counted: counted(services))
      services.index_with(0).merge(DailyBonusClaim.connection.select_all(sql, "Game::ServiceFigures").cast_values.to_h)
    end

    def self.counted(services = Services::KEYS)
      services.flat_map { it == "bourse" ? [ bourse ] : BRANCHES.fetch(it) }.join(" UNION ALL ")
    end

    def self.bourse
      "SELECT 'bourse', movements.player_id, movements.amount, movements.counted_at FROM (#{MarketPort.picoin_movements.to_sql}) AS movements"
    end
    private_class_method :bourse
  end
end
