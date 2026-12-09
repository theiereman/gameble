module Game
  # The achievement metrics that read the catalog, built from Catalog's relations when asked.
  module CatalogMetricSql
    KEYS = %i[epics_obtained legendaries_obtained sets_completed two_rare_or_better_capsules repeated_game_capsules all_common_capsules
              old_and_new_game_capsules capsules_without_rare_streak most_copies_of_a_game largest_custom_set largest_completed_custom_set].freeze

    def self.call(key) = public_send(key)

    def self.epics_obtained = obtained(Catalog::Rarity::TIERS.key(:epic))

    def self.legendaries_obtained = obtained(Catalog::Rarity::TIERS.key(:legendary))

    def self.sets_completed
      <<~SQL.squish
        SELECT COUNT(DISTINCT (sets.kind, sets.key)) FROM game_set_tiers
          JOIN (#{Catalog::Relations.sets.facts.to_sql}) AS sets ON sets.id = game_set_tiers.set_id
         WHERE game_set_tiers.player_id = :player_id AND game_set_tiers.tier = 'complete'
      SQL
    end

    def self.two_rare_or_better_capsules
      <<~SQL.squish
        SELECT COUNT(*) FROM game_packs
         WHERE #{AchievementProgress::OPENED_REGULAR_PACKS}
           AND (SELECT COUNT(*) FROM #{drawn_card_seasons} WHERE editions.rarity >= #{Catalog::Rarity::TIERS.key(:rare)}) >= 2
      SQL
    end

    def self.repeated_game_capsules
      <<~SQL.squish
        SELECT COUNT(*) FROM game_packs
         WHERE #{AchievementProgress::OPENED_PACKS}
           AND (SELECT COUNT(*) - COUNT(DISTINCT editions.card_id) FROM #{drawn_card_seasons}) > 0
      SQL
    end

    def self.all_common_capsules
      <<~SQL.squish
        SELECT COUNT(*) FROM game_packs
         WHERE #{AchievementProgress::OPENED_REGULAR_PACKS}
           AND (SELECT COUNT(*) FROM #{drawn_card_seasons} WHERE editions.rarity = #{Catalog::Rarity::TIERS.key(:common)}) >= #{Pack::SIZE}
      SQL
    end

    def self.old_and_new_game_capsules
      <<~SQL.squish
        SELECT COUNT(*) FROM game_packs
         WHERE #{AchievementProgress::OPENED_PACKS}
           AND EXISTS (SELECT 1 FROM #{drawn_cards} WHERE cards.release_date < DATE '2000-01-01')
           AND EXISTS (SELECT 1 FROM #{drawn_cards} WHERE cards.release_date >= DATE '2025-01-01')
      SQL
    end

    def self.capsules_without_rare_streak
      AchievementProgress.pack_run_sql(
        "EXISTS (SELECT 1 FROM #{drawn_card_seasons} WHERE editions.rarity >= #{Catalog::Rarity::TIERS.key(:rare)})",
        AchievementProgress::OPENED_REGULAR_PACKS, only: "NOT flag"
      )
    end

    def self.most_copies_of_a_game
      <<~SQL.squish
        SELECT COALESCE(MAX(copies), 0) FROM (
          SELECT SUM(game_holdings.quantity) AS copies FROM game_holdings
            JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
           WHERE game_holdings.player_id = :player_id
           GROUP BY editions.card_id
        ) AS held
      SQL
    end

    def self.held_games
      <<~SQL.squish
        SELECT editions.card_id FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id
         GROUP BY editions.card_id HAVING SUM(game_holdings.quantity) > 0
      SQL
    end

    def self.largest_custom_set = "SELECT COALESCE(MAX(games), 0) FROM (#{custom_set_sizes}) AS custom_sets"

    def self.largest_completed_custom_set = "SELECT COALESCE(MAX(games), 0) FROM (#{custom_set_sizes}) AS custom_sets WHERE held = games"

    def self.obtained(rarity)
      <<~SQL.squish
        SELECT COUNT(DISTINCT editions.card_id) FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id AND editions.rarity = #{Integer(rarity)}
      SQL
    end

    def self.drawn_card_seasons
      "unnest(game_packs.card_season_ids) AS drawn(card_season_id) JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = drawn.card_season_id"
    end

    def self.drawn_cards = "#{drawn_card_seasons} JOIN (#{Catalog::Relations.cards.facts.to_sql}) AS cards ON cards.id = editions.card_id"

    def self.custom_set_sizes
      <<~SQL.squish
        SELECT COUNT(*) AS games, COUNT(*) FILTER (WHERE game_custom_set_games.card_id IN (#{held_games})) AS held
          FROM game_custom_set_games
          JOIN game_custom_sets ON game_custom_sets.id = game_custom_set_games.custom_set_id
         WHERE game_custom_sets.player_id = :player_id AND game_custom_sets.kind = 'custom'
         GROUP BY game_custom_set_games.custom_set_id
      SQL
    end

    private_class_method :obtained, :drawn_card_seasons, :drawn_cards, :custom_set_sizes
  end
end
