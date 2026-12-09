module Game
  module HeldEditions
    def self.call(player, card_id:)
      return [] if player.nil?

      rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql(card_id), { player_id: player.id } ]), "Game::HeldEditions")
      rows.map { |rarity, season_number, quantity| [ Catalog::Rarity::TIERS.fetch(rarity.to_i).to_s, season_number.to_i, quantity.to_i ] }
    end

    def self.sql(card_id)
      editions = Catalog::Relations.card_seasons.facts.rated.of_cards(card_id).with_season_number
      <<~SQL.squish
        SELECT editions.rarity, editions.season_number, game_holdings.quantity
          FROM game_holdings
          JOIN (#{editions.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
         ORDER BY editions.rarity DESC, editions.season_number
      SQL
    end
    private_class_method :sql
  end
end
