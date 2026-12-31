module Game
  # A player's feats on the duels won by playing them out: the widest gap between the two scores and the wins by one point.
  module DuelFeats
    Feats = Data.define(:widest_margin, :one_point_wins)
    NONE = Feats.new(widest_margin: 0, one_point_wins: 0)

    SQL = <<~SQL.squish.freeze
      SELECT COALESCE(MAX(#{DuelAchievementMetrics::MARGIN}), 0), COUNT(*) FILTER (WHERE #{DuelAchievementMetrics::MARGIN} = 1)
        FROM #{DuelAchievementMetrics::OWN_PLAYED_OUT_WINS}
    SQL

    def self.call(player)
      return NONE if player.nil?

      row = Duel.connection.select_rows(Duel.sanitize_sql_array([ SQL, { player_id: player.id } ]), "Game::DuelFeats").first
      Feats.new(*row.map(&:to_i))
    end
  end
end
