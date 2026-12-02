module Game
  module SeatRace
    Standing = Data.define(:player_id, :figure, :last_counted_at)

    SEATED_GRADE = 3

    SQL = <<~SQL.squish.freeze
      WITH counted (service, player_id, amount, counted_at) AS (
        SELECT 'archives', player_id, 1, reached_at FROM game_set_tiers WHERE tier = 'complete'
        UNION ALL
        SELECT 'bourse', player_id, ABS(available_delta + committed_delta), created_at FROM game_market_ledger_entries
         WHERE kind IN ('sale', 'purchase', 'mint') AND available_delta + committed_delta <> 0
        UNION ALL
        SELECT 'exchanges', proposer_id, 1, closed_at FROM game_trades WHERE status = 'accepted'
        UNION ALL
        SELECT 'exchanges', recipient_id, 1, closed_at FROM game_trades WHERE status = 'accepted'
        UNION ALL
        SELECT 'exploration', player_id, 1, discovered_at FROM game_first_discoveries
        UNION ALL
        SELECT 'strategy', game_duel_seats.player_id, 1, game_duels.ended_at FROM game_duel_seats
          JOIN game_duels ON game_duels.id = game_duel_seats.duel_id AND game_duels.state = 'finished' AND NOT game_duels.practice
      )
      SELECT counted.service, counted.player_id, SUM(counted.amount)::bigint AS figure, MAX(counted.counted_at) AS last_counted_at
        FROM counted
        JOIN game_service_grades ON game_service_grades.player_id = counted.player_id
         AND game_service_grades.service = counted.service AND game_service_grades.grade >= :grade
       WHERE counted.counted_at >= COALESCE(:from, '-infinity'::timestamp) AND counted.counted_at < :to
         AND counted.player_id IN (%<active_members>s)
       GROUP BY counted.service, counted.player_id
      HAVING SUM(counted.amount) >= 1
       ORDER BY counted.service, figure DESC, last_counted_at, counted.player_id
    SQL

    def self.call(from:, to:)
      sql = format(DailyBonusClaim.sanitize_sql_array([ SQL, { grade: SEATED_GRADE, from:, to: } ]),
        active_members: DailyBonusClaim.of_active_members(to).select(:player_id).to_sql)
      standings = DailyBonusClaim.connection.select_all(sql, "Game::SeatRace").cast_values
        .group_by(&:first).transform_values { |rows| rows.map { |_, player_id, figure, at| Standing.new(player_id:, figure:, last_counted_at: at) } }
      Services::KEYS.to_h { [ it, standings.fetch(it, []) ] }
    end
  end
end
