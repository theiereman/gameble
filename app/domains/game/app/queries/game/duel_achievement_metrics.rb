module Game
  module DuelAchievementMetrics
    FINISHED_DUEL = "game_duels AS duel JOIN game_duel_seats AS seat ON seat.duel_id = duel.id".freeze
    OWN_FINISHED_DUELS = "#{FINISHED_DUEL} WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND seat.player_id = :player_id".freeze
    OWN_DUELS = "#{OWN_FINISHED_DUELS} AND duel.rules_version >= #{DuelRules::V2::VERSION}".freeze
    OWN_WINS = "#{OWN_DUELS} AND duel.result = seat.role".freeze
    OWN_FOUGHT_WINS = "#{OWN_WINS} AND duel.ending IN ('ko', 'own_riposte_ko', 'life')".freeze

    OWN_LIFE = "CASE seat.role WHEN 'challenger' THEN duel.challenger_life ELSE duel.opponent_life END".freeze
    STARTING_LIFE = "CASE WHEN duel.first_caller = seat.role THEN #{DuelRules::V2::FIRST_LIFE} ELSE #{DuelRules::V2::SECOND_LIFE} END".freeze

    OPPONENTS_SQL = <<~SQL.squish.freeze
      SELECT COUNT(DISTINCT COALESCE(other.player_id::text, 'deleted')) FROM #{FINISHED_DUEL}
        JOIN game_duel_seats AS other ON other.duel_id = duel.id AND other.role <> seat.role
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version >= #{DuelRules::V2::VERSION} AND seat.player_id = :player_id
    SQL

    RECIPES_WON_SQL = <<~SQL.squish.freeze
      SELECT COUNT(DISTINCT deck.recipe) FROM #{FINISHED_DUEL}
        JOIN game_decks AS deck ON deck.token = seat.deck_token AND deck.recipe IS NOT NULL
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version >= #{DuelRules::V2::VERSION}
         AND seat.player_id = :player_id AND duel.result = seat.role
    SQL

    HITS_SQL = <<~SQL.squish.freeze
      SELECT (CASE shot.shooter WHEN 'challenger' THEN duel.challenger_cards ELSE duel.opponent_cards END -> shot.card_index ->> 'card_season_id')::bigint,
             (CASE shot.shooter WHEN 'challenger' THEN duel.opponent_cards ELSE duel.challenger_cards END -> shot.target_index ->> 'card_season_id')::bigint,
             COUNT(*)
        FROM game_duel_shots AS shot
        JOIN game_duels AS duel ON duel.id = shot.duel_id
        JOIN game_duel_seats AS seat ON seat.duel_id = duel.id AND seat.role = shot.shooter
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version >= #{DuelRules::V2::VERSION}
         AND seat.player_id = :player_id AND shot.hit
       GROUP BY 1, 2
    SQL

    SQL = {
      duels_finished: "SELECT COUNT(*) FROM #{OWN_DUELS}",
      duels_won: "SELECT COUNT(*) FROM #{OWN_WINS}",
      shutout_duels: "SELECT COUNT(*) FROM #{OWN_FOUGHT_WINS} AND #{OWN_LIFE} = #{STARTING_LIFE}",
      last_life_wins: "SELECT COUNT(*) FROM #{OWN_FOUGHT_WINS} AND #{OWN_LIFE} = 1",
      distinct_duel_opponents: OPPONENTS_SQL,
      distinct_recipes_won: RECIPES_WON_SQL
    }.freeze

    def self.common_beats_legendary_shots(player)
      hits = Game::Duel.connection.select_rows(Game::Duel.sanitize_sql_array([ HITS_SQL, { player_id: player.id } ]), "Game::AchievementProgress")
      rarities = Catalog::CardSeason.where(id: hits.flat_map { it.first(2) }.uniq).pluck(:id, :rarity).to_h
      hits.sum { |shooting, target, count| rarities[shooting] == "common" && rarities[target] == "legendary" ? count : 0 }
    end
  end
end
