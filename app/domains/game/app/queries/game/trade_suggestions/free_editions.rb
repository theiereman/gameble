module Game
  module TradeSuggestions
    module FreeEditions
      Edition = Data.define(:card_season_id, :free, :rarity, :season_number, :slug)

      def self.free_sql
        <<~SQL.squish
          SELECT game_holdings.player_id, editions.card_id, game_holdings.card_season_id,
                 game_holdings.quantity - game_holdings.reserved AS free, COALESCE(editions.rarity, 0) AS rarity,
                 editions.season_number, cards.slug
            FROM game_holdings
            JOIN (#{Catalog::Relations.card_seasons.facts.with_season_number.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
            JOIN (#{Catalog::Relations.cards.facts.to_sql}) AS cards ON cards.id = editions.card_id
           WHERE game_holdings.player_id IN (:player_ids) AND game_holdings.quantity > game_holdings.reserved
             AND (:all_cards OR editions.card_id IN (:card_ids))
        SQL
      end
      private_class_method :free_sql

      def self.call(player_ids, card_ids)
        sql = Holding.sanitize_sql_array([ free_sql, { player_ids:, card_ids: card_ids || [ 0 ], all_cards: card_ids.nil? } ])
        Holding.connection.select_rows(sql, "Game::TradeSuggestions::FreeEditions")
          .group_by { |player_id, card_id| [ player_id.to_i, card_id.to_i ] }
          .transform_values do |rows|
            rows.map do |_, _, card_season_id, free, rarity, season_number, slug|
              Edition.new(card_season_id: card_season_id.to_i, free: free.to_i, rarity: rarity.to_i, season_number: season_number.to_i, slug:)
            end
          end
      end

      def self.card_ids_of(card_season_ids)
        Catalog::Relations.card_seasons.facts.where(id: card_season_ids).to_h { [ it.id, it.card_id ] }
      end

      def self.spare(editions) = editions.select { it.free.positive? }

      def self.placed(editions) = spare(editions).max_by { [ it.free, -it.season_number ] }

      def self.copies(editions) = editions.sum(&:free)
    end
  end
end
