module Game
  module Market
    # What a player can entrust of one card: nil when the CONFIER button must be absent, else its free and reserved copies.
    module CardEntrustment
      State = Data.define(:free, :reserved)

      def self.sql(card_id)
        <<~SQL.squish
          SELECT COALESCE(SUM(held.quantity - held.reserved), 0), COALESCE(SUM(held.reserved), 0)
            FROM #{EditionJoins.held}
            JOIN (#{Catalog::CardSeasonFacts.call.rated.of_cards(card_id).to_sql}) AS editions ON editions.id = held.card_season_id
           WHERE held.player_id = :player_id AND held.quantity > 0
        SQL
      end
      private_class_method :sql

      def self.call(player, card_id:, state: MarketState.call)
        return if player.nil? || !(state.first_opened? && state.open?)

        sql = ApplicationRecord.sanitize_sql_array([ sql(card_id), { player_id: player.id } ])
        free, reserved = ApplicationRecord.connection.select_rows(sql, "Game::Market::CardEntrustment").first.map(&:to_i)
        State.new(free:, reserved:) if free.positive? || reserved.positive?
      end
    end
  end
end
