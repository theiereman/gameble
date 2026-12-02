module Game
  module ServiceMeasures
    Measure = Data.define(:player_id, :figures, :days_of_service, :feats)

    SQL = <<~SQL.squish.freeze
      WITH members AS (%<active_members>s),
           counted (service, player_id, amount, counted_at) AS (%<counted>s),
           figures AS (SELECT service, player_id, SUM(amount)::bigint AS figure FROM counted
                        WHERE player_id IN (SELECT player_id FROM members) GROUP BY service, player_id)
      SELECT members.player_id,
             #{Services::KEYS.map { "COALESCE(SUM(figures.figure) FILTER (WHERE figures.service = '#{it}'), 0)::bigint AS #{it}" }.join(", ")},
             (SELECT COUNT(*) FROM game_daily_bonus_claims WHERE game_daily_bonus_claims.player_id = members.player_id) AS days_of_service,
             ARRAY(SELECT achievement FROM game_achievement_unlocks
               WHERE game_achievement_unlocks.player_id = members.player_id AND game_achievement_unlocks.achievement IN (:feats)) AS feats
        FROM members
        LEFT JOIN figures ON figures.player_id = members.player_id
       GROUP BY members.player_id
       ORDER BY members.player_id
    SQL

    def self.call(now:)
      sql = format(DailyBonusClaim.sanitize_sql_array([ SQL, { feats: Services::FEATS.values } ]),
        active_members: DailyBonusClaim.of_active_members(now).distinct.select(:player_id).to_sql, counted: ServiceFigures.counted)
      DailyBonusClaim.connection.select_all(sql, "Game::ServiceMeasures").cast_values.map do |player_id, *figures, days_of_service, feats|
        Measure.new(player_id:, figures: Services::KEYS.zip(figures).to_h, days_of_service:, feats: Services::FEATS.select { |_, feat| feats.include?(feat) }.keys)
      end
    end
  end
end
