module Game
  module DuelAchievementMetrics
    FINISHED_DUEL = "game_duels AS duel JOIN game_duel_seats AS seat ON seat.duel_id = duel.id".freeze
    OWN_FINISHED_DUELS = "#{FINISHED_DUEL} WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND seat.player_id = :player_id".freeze
    SINCE_THE_BETA = "duel.rules_version >= #{DuelRules.shooting::VERSION}".freeze
    OWN_DUELS = "#{OWN_FINISHED_DUELS} AND #{SINCE_THE_BETA}".freeze
    OWN_WINS = "#{OWN_DUELS} AND duel.result = seat.role".freeze

    SINCE_LANES = "duel.rules_version >= #{DuelRules.of_kind(:lanes)::VERSION}".freeze
    PLAYED_OUT_WIN = "#{SINCE_LANES} AND duel.ending IN ('points', 'spent') AND duel.result = seat.role".freeze
    OWN_PLAYED_OUT_WINS = "#{OWN_FINISHED_DUELS} AND #{PLAYED_OUT_WIN}".freeze
    MARGIN = "ABS(duel.challenger_score - duel.opponent_score)".freeze
    SEASON_MARGIN = 10
    NARROWEST = "CASE WHEN duel.rules_version >= #{DuelRules.arena::VERSION} THEN #{SEASON_MARGIN} ELSE 1 END".freeze
    LOADOUT_TOKENS = Loadouts.tokens.map { "'#{it}'" }.join(", ").freeze
    OWN_CARDS_OUT = "CASE seat.role WHEN 'challenger' THEN duel.challenger_cards_out ELSE duel.opponent_cards_out END".freeze

    OPPONENTS_SQL = <<~SQL.squish.freeze
      SELECT COUNT(DISTINCT COALESCE(other.player_id::text, 'deleted')) FROM #{FINISHED_DUEL}
        JOIN game_duel_seats AS other ON other.duel_id = duel.id AND other.role <> seat.role
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND #{SINCE_THE_BETA} AND seat.player_id = :player_id
    SQL

    WINNING_DECKS_SQL = <<~SQL.squish.freeze
      SELECT duel.id, (card.value ->> 'card_season_id')::bigint, card.value ->> 'rarity'
        FROM #{FINISHED_DUEL}
       CROSS JOIN LATERAL jsonb_array_elements(CASE seat.role WHEN 'challenger' THEN duel.challenger_cards ELSE duel.opponent_cards END) AS card
       WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND seat.player_id = :player_id AND #{PLAYED_OUT_WIN}
    SQL

    HUMBLE_RARITIES = %w[common uncommon].freeze

    SQL = {
      duels_finished: "SELECT COUNT(*) FROM #{OWN_DUELS}",
      duels_won: "SELECT COUNT(*) FROM #{OWN_WINS}",
      untouched_duel_wins: "SELECT COUNT(*) FROM #{OWN_PLAYED_OUT_WINS} AND #{OWN_CARDS_OUT} = 0",
      one_point_duel_wins: "SELECT COUNT(*) FROM #{OWN_PLAYED_OUT_WINS} AND #{MARGIN} BETWEEN 1 AND #{NARROWEST}",
      distinct_duel_opponents: OPPONENTS_SQL,
      game_decks_duel_wins: "SELECT GREATEST(COUNT(DISTINCT seat.recipe), COUNT(DISTINCT seat.deck_token) FILTER (WHERE seat.deck_token IN (#{LOADOUT_TOKENS}))) FROM #{OWN_WINS} AND #{SINCE_LANES}"
    }.freeze

    def self.humble_deck_duel_wins(player)
      rows = Game::Duel.connection.select_rows(Game::Duel.sanitize_sql_array([ WINNING_DECKS_SQL, { player_id: player.id } ]), "Game::AchievementProgress")
      rarities = Catalog::CardSeason.where(id: rows.filter_map(&:second).uniq).pluck(:id, :rarity).to_h
      rows.group_by(&:first).count do |_, cards|
        cards.all? { |_, card_season_id, season_rarity| HUMBLE_RARITIES.include?(season_rarity || rarities[card_season_id]) }
      end
    end
  end
end
