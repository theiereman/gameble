module Game
  module Market
    module CollectionPrices
      SORTS = { "price_asc" => "ASC", "price_desc" => "DESC" }.freeze

      Choice = Data.define(:sort, :minimum, :maximum) do
        def sorted? = !sort.nil?

        def filtered? = !minimum.nil? || !maximum.nil?

        def active? = sorted? || filtered?

        def count = (sorted? ? 1 : 0) + [ minimum, maximum ].compact.size

        def params = { sort:, min_price: minimum, max_price: maximum }.compact
      end

      NONE = Choice.new(sort: nil, minimum: nil, maximum: nil)

      def self.price_join(outer)
        held = Catalog::Relations.card_seasons.facts.to_sql
        <<~SQL.squish
          LEFT JOIN LATERAL (
            SELECT edition_prices.average, edition_prices.sales_used
              FROM (
                SELECT game_holdings.card_season_id
                  FROM game_holdings
                  JOIN (#{held}) held_seasons ON held_seasons.id = game_holdings.card_season_id
                 WHERE game_holdings.player_id = CAST(:owner_id AS bigint) AND game_holdings.quantity > 0
                   AND held_seasons.card_id = #{outer}.card_id
                UNION ALL
                SELECT #{outer}.id
                 WHERE NOT EXISTS (
                   SELECT 1 FROM game_holdings
                     JOIN (#{held}) held_seasons ON held_seasons.id = game_holdings.card_season_id
                    WHERE game_holdings.player_id = CAST(:owner_id AS bigint) AND game_holdings.quantity > 0
                      AND held_seasons.card_id = #{outer}.card_id)
              ) candidates
              LEFT JOIN game_market_edition_prices edition_prices ON edition_prices.card_season_id = candidates.card_season_id
             ORDER BY edition_prices.average DESC NULLS LAST, candidates.card_season_id
             LIMIT 1
          ) card_price ON TRUE
        SQL
      end
      private_class_method :price_join

      def self.choice(sort:, minimum:, maximum:, state: MarketState.call)
        return NONE unless state.first_opened?

        Choice.new(sort: (sort if SORTS.key?(sort)), minimum: amount(minimum), maximum: amount(maximum))
      end

      def self.apply(relation, choice, owner:)
        return relation unless choice.active?

        relation = relation.joins(Holding.sanitize_sql_array([ price_join(relation.table.name), { owner_id: owner&.id } ]))
        relation = relation.where("card_price.average >= ?", choice.minimum) if choice.minimum
        relation = relation.where("card_price.average <= ?", choice.maximum) if choice.maximum
        return relation unless choice.sorted?

        relation.reorder(Arel.sql("card_price.average IS NULL"), Arel.sql("card_price.average #{SORTS.fetch(choice.sort)}"), :number, :id)
      end

      def self.for_cards(tiles, owner:)
        return {} if tiles.empty?

        cards = Catalog::Relations.card_seasons.where(id: tiles.map(&:first))
        joined = cards.joins(Holding.sanitize_sql_array([ price_join(cards.table.name), { owner_id: owner&.id } ]))
        joined.pluck(:card_id, "card_price.average", "card_price.sales_used").to_h do |card_id, average, sales_used|
          [ card_id.to_i, EditionPrices::Price.new(average: average&.to_i, sales_used: sales_used.to_i) ]
        end
      end

      def self.amount(value) = TypedAmount.filter_bound(value)
      private_class_method :amount
    end
  end
end
