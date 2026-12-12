module Game
  module DuelAchievementMetrics
    FINISHED_DUEL = "game_duels AS duel JOIN game_duel_seats AS seat ON seat.duel_id = duel.id".freeze
    OWN_FINISHED_DUELS = "#{FINISHED_DUEL} WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND seat.player_id = :player_id".freeze
    SINCE_THE_BETA = "duel.rules_version >= #{DuelRules.shooting::VERSION}".freeze
    OWN_DUELS = "#{OWN_FINISHED_DUELS} AND #{SINCE_THE_BETA}".freeze
    OWN_WINS = "#{OWN_DUELS} AND duel.result = seat.role".freeze

    SINCE_LANES = "duel.rules_version >= #{DuelRules.of_kind(:lanes)::VERSION}".freeze
    LANES_POINT_WIN = "#{SINCE_LANES} AND duel.ending = 'points' AND duel.result = seat.role".freeze
    OWN_LANES_POINT_WINS = "#{OWN_FINISHED_DUELS} AND #{LANES_POINT_WIN}".freeze
    MARGIN = "ABS(duel.challenger_score - duel.opponent_score)".freeze
    OWN_CARDS_OUT = "CASE seat.role WHEN 'challenger' THEN duel.challenger_cards_out ELSE duel.opponent_cards_out END".freeze

    OPPONENTS_SQL = <<~SQL.squish.freeze
      SELECT COUNT(DISTINCT COALESCE(other.player_id::text, 'deleted')) FROM #{FINISHED_DUEL}
        JOIN game_duel_seats AS other ON other.duel_id = duel.id AND other.role <> seat.role
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND #{SINCE_THE_BETA} AND seat.player_id = :player_id
    SQL

    WINNING_DECKS_SQL = <<~SQL.squish.freeze
      SELECT duel.id, (card.value ->> 'card_season_id')::bigint
        FROM #{FINISHED_DUEL}
       CROSS JOIN LATERAL jsonb_array_elements(CASE seat.role WHEN 'challenger' THEN duel.challenger_cards ELSE duel.opponent_cards END) AS card
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND seat.player_id = :player_id AND #{LANES_POINT_WIN}
    SQL

    HUMBLE_RARITIES = %w[common uncommon].freeze

    SQL = {
      duels_finished: "SELECT COUNT(*) FROM #{OWN_DUELS}",
      duels_won: "SELECT COUNT(*) FROM #{OWN_WINS}",
      untouched_duel_wins: "SELECT COUNT(*) FROM #{OWN_LANES_POINT_WINS} AND #{OWN_CARDS_OUT} = 0",
      one_point_duel_wins: "SELECT COUNT(*) FROM #{OWN_LANES_POINT_WINS} AND #{MARGIN} = 1",
      distinct_duel_opponents: OPPONENTS_SQL,
      game_decks_duel_wins: "SELECT COUNT(DISTINCT seat.recipe) FROM #{OWN_WINS} AND #{SINCE_LANES}"
    }.freeze

    def self.humble_deck_duel_wins(player)
      rows = Game::Duel.connection.select_rows(Game::Duel.sanitize_sql_array([ WINNING_DECKS_SQL, { player_id: player.id } ]), "Game::AchievementProgress")
      rarities = Catalog::CardSeason.where(id: rows.map(&:last).uniq).pluck(:id, :rarity).to_h
      rows.group_by(&:first).count { |_, cards| cards.all? { |_, card_season_id| HUMBLE_RARITIES.include?(rarities[card_season_id]) } }
    end
  end
end
