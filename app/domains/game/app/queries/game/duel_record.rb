module Game
  module DuelRecord
    Record = Data.define(:wins, :losses, :draws)
    NONE = Record.new(wins: 0, losses: 0, draws: 0)

    OWN_DUELS = "#{DuelAchievementMetrics::OWN_FINISHED_DUELS} AND duel.rules_version >= #{DuelRules.shooting::VERSION}".freeze

    WINS_SQL = "SELECT COUNT(*) FROM #{OWN_DUELS} AND duel.result = seat.role".freeze
    LOSSES_SQL = "SELECT COUNT(*) FROM #{OWN_DUELS} AND duel.result <> 'draw' AND duel.result <> seat.role".freeze
    DRAWS_SQL = "SELECT COUNT(*) FROM #{OWN_DUELS} AND duel.result = 'draw'".freeze

    SQL = "SELECT (#{WINS_SQL}), (#{LOSSES_SQL}), (#{DRAWS_SQL})".freeze

    AGAINST_SQL = <<~SQL.squish.freeze
      SELECT other.player_id,
             COUNT(*) FILTER (WHERE duel.result = seat.role),
             COUNT(*) FILTER (WHERE duel.result <> 'draw' AND duel.result <> seat.role),
             COUNT(*) FILTER (WHERE duel.result = 'draw')
        FROM #{DuelAchievementMetrics::FINISHED_DUEL}
        JOIN game_duel_seats AS other ON other.duel_id = duel.id AND other.role <> seat.role
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version >= #{DuelRules.shooting::VERSION}
         AND seat.player_id = :player_id AND other.player_id IN (:other_ids)
       GROUP BY other.player_id
    SQL

    def self.against(player, others)
      return {} if player.nil? || others.empty?

      sql = Duel.sanitize_sql_array([ AGAINST_SQL, { player_id: player.id, other_ids: others.map(&:id) } ])
      rows = Duel.connection.select_rows(sql, "Game::DuelRecord.against").to_h { |id, *counts| [ id.to_i, Record.new(*counts.map(&:to_i)) ] }
      others.to_h { [ it.id, rows.fetch(it.id, NONE) ] }
    end

    def self.call(player)
      return NONE if player.nil?

      row = Duel.connection.select_rows(Duel.sanitize_sql_array([ SQL, { player_id: player.id } ]), "Game::DuelRecord").first
      Record.new(*row.map(&:to_i))
    end
  end
end
