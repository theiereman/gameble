module Game
  module Market
    # The editions of a list of holdings with their card and its titles; the aliases are `editions`, `cards`, `localised` and `fallback`.
    module EditionJoins
      def self.held = "(#{Game::HoldingFacts.call.to_sql}) held"

      def self.editions(on: "held")
        <<~SQL.squish
          JOIN (#{Catalog::CardSeasonFacts.call.with_season_number.to_sql}) AS editions ON editions.id = #{on}.card_season_id
          JOIN (#{Catalog::CardFacts.call.to_sql}) AS cards ON cards.id = editions.card_id
        SQL
      end

      def self.titles(localised: "LEFT JOIN")
        texts = Catalog::CardTextFacts.call.to_sql
        <<~SQL.squish
          #{localised} (#{texts}) AS localised ON localised.card_id = cards.id AND localised.locale = :locale
          LEFT JOIN (#{texts}) AS fallback ON fallback.card_id = cards.id AND fallback.locale = 'en'
        SQL
      end
    end
  end
end
