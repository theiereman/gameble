module Game
  module ServiceMeasures
    Measure = Data.define(:player_id, :figures, :days_of_service, :feats)

    SQL = <<~SQL.squish.freeze
      WITH members AS (%<active_members>s)
      SELECT members.player_id,
             (SELECT COUNT(*) FROM game_set_tiers
               WHERE game_set_tiers.player_id = members.player_id AND game_set_tiers.tier = 'complete') AS archives,
             (SELECT COALESCE(SUM(ABS(available_delta + committed_delta)), 0)::bigint FROM game_market_ledger_entries
               WHERE game_market_ledger_entries.player_id = members.player_id
                 AND game_market_ledger_entries.kind IN ('sale', 'purchase', 'mint')) AS bourse,
             (SELECT COUNT(*) FROM game_trades
               WHERE game_trades.status = 'accepted'
                 AND (game_trades.proposer_id = members.player_id OR game_trades.recipient_id = members.player_id)) AS exchanges,
             (SELECT COUNT(*) FROM game_first_discoveries WHERE game_first_discoveries.player_id = members.player_id) AS exploration,
             (SELECT COUNT(*) FROM game_duel_seats
                JOIN game_duels ON game_duels.id = game_duel_seats.duel_id AND game_duels.state = 'finished' AND NOT game_duels.practice
               WHERE game_duel_seats.player_id = members.player_id) AS strategy,
             (SELECT COUNT(*) FROM game_daily_bonus_claims WHERE game_daily_bonus_claims.player_id = members.player_id) AS days_of_service,
             ARRAY(SELECT achievement FROM game_achievement_unlocks
               WHERE game_achievement_unlocks.player_id = members.player_id AND game_achievement_unlocks.achievement IN (:feats)) AS feats
        FROM members
       ORDER BY members.player_id
    SQL

    def self.call(now:)
      sql = format(DailyBonusClaim.sanitize_sql_array([ SQL, { feats: Services::FEATS.values } ]),
        active_members: DailyBonusClaim.of_active_members(now).distinct.select(:player_id).to_sql)
      DailyBonusClaim.connection.select_all(sql, "Game::ServiceMeasures").cast_values.map do |player_id, *figures, days_of_service, feats|
        Measure.new(player_id:, figures: Services::KEYS.zip(figures).to_h, days_of_service:, feats: Services::FEATS.select { |_, feat| feats.include?(feat) }.keys)
      end
    end
  end
end
