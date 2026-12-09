module Game
  module TierCounts
    def self.call(player)
      counts = Catalog::Rarity::TIERS.keys.index_with(0)
      return counts if player.nil?

      rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, { player_id: player.id } ]), "Game::TierCounts")
      rows.each { |tier, copies| counts[tier.to_i] = copies.to_i }
      counts
    end

    def self.sql
      <<~SQL.squish
        SELECT editions.rarity AS tier, SUM(game_holdings.quantity) AS copies
          FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.rated.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
         GROUP BY editions.rarity
      SQL
    end
    private_class_method :sql
  end
end
