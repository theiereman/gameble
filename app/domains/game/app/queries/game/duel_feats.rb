module Game
  # A player's feats on the lanes duels won on points: the widest gap between the two scores and the wins by one point.
  module DuelFeats
    Feats = Data.define(:widest_margin, :one_point_wins)
    NONE = Feats.new(widest_margin: 0, one_point_wins: 0)

    LANES_POINT_WIN = "duel.rules_version >= #{DuelRules.of_kind(:lanes)::VERSION} AND duel.ending = 'points' AND duel.result = seat.role".freeze
    MARGIN = "ABS(duel.challenger_score - duel.opponent_score)".freeze

    SQL = <<~SQL.squish.freeze
      SELECT COALESCE(MAX(#{MARGIN}), 0), COUNT(*) FILTER (WHERE #{MARGIN} = 1)
        FROM #{DuelAchievementMetrics::OWN_FINISHED_DUELS} AND #{LANES_POINT_WIN}
    SQL

    def self.call(player)
      return NONE if player.nil?

      row = Duel.connection.select_rows(Duel.sanitize_sql_array([ SQL, { player_id: player.id } ]), "Game::DuelFeats").first
      Feats.new(*row.map(&:to_i))
    end
  end
end
