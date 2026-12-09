module Game
  module Market
    # What a player can entrust of one card: nil when the CONFIER button must be absent, else its free and reserved copies.
    module CardEntrustment
      State = Data.define(:free, :reserved)

      def self.sql(card_id)
        <<~SQL.squish
          SELECT COALESCE(SUM(game_holdings.quantity - game_holdings.reserved), 0), COALESCE(SUM(game_holdings.reserved), 0)
            FROM game_holdings
            JOIN (#{Catalog::Relations.card_seasons.facts.rated.of_cards(card_id).to_sql}) AS editions ON editions.id = game_holdings.card_season_id
           WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
        SQL
      end
      private_class_method :sql

      def self.call(player, card_id:, state: MarketState.call)
        return if player.nil? || !(state.first_opened? && state.open?)

        sql = Holding.sanitize_sql_array([ sql(card_id), { player_id: player.id } ])
        free, reserved = Holding.connection.select_rows(sql, "Game::Market::CardEntrustment").first.map(&:to_i)
        State.new(free:, reserved:) if free.positive? || reserved.positive?
      end
    end
  end
end
