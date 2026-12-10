module Game
  module Market
    # The title and season number of card-seasons, whether or not the player still holds them free.
    module CardNames
      Name = Data.define(:title, :season_number)

      def self.names_sql
        <<~SQL.squish
          SELECT editions.id, editions.season_number, COALESCE(localised.title, fallback.title, cards.slug) AS title
            FROM (#{Catalog::CardSeasonFacts.call.with_season_number.to_sql}) AS editions
            JOIN (#{Catalog::CardFacts.call.to_sql}) AS cards ON cards.id = editions.card_id
            #{EditionJoins.titles}
           WHERE editions.id IN (:ids)
        SQL
      end
      private_class_method :names_sql

      def self.call(card_season_ids, locale: I18n.locale)
        return {} if card_season_ids.empty?

        sql = ApplicationRecord.sanitize_sql_array([ names_sql, { ids: card_season_ids.to_a, locale: locale.to_s } ])
        ApplicationRecord.connection.select_rows(sql, "Game::Market::CardNames").to_h { |id, number, title| [ id.to_i, Name.new(title:, season_number: number.to_i) ] }
      end
    end
  end
end
