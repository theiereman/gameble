module Game
  module SpareCopies
    def self.by_game(player_ids, card_ids: nil)
      return {} if player_ids.empty? || card_ids&.empty?

      sql = "#{per_game(card_ids)} HAVING SUM(game_holdings.quantity - game_holdings.reserved) > 1"
      Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, { player_ids: } ]), "Game::SpareCopies.by_game")
        .to_h { |player_id, card_id, spare| [ [ player_id.to_i, card_id.to_i ], spare.to_i ] }
    end

    def self.total(player)
      return 0 if player.nil?

      sql = "SELECT COALESCE(SUM(games.spare), 0) FROM (#{per_game(nil)}) games"
      Holding.connection.select_value(Holding.sanitize_sql_array([ sql, { player_ids: [ player.id ] } ]), "Game::SpareCopies.total").to_i
    end

    def self.per_game(card_ids)
      editions = Catalog::Relations.card_seasons.facts.rated
      editions = editions.of_cards(card_ids) if card_ids
      <<~SQL.squish
        SELECT game_holdings.player_id, editions.card_id,
               GREATEST(SUM(game_holdings.quantity - game_holdings.reserved) - 1, 0) AS spare
          FROM game_holdings
          JOIN (#{editions.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id IN (:player_ids) AND game_holdings.quantity > 0
         GROUP BY game_holdings.player_id, editions.card_id
      SQL
    end
    private_class_method :per_game
  end
end
