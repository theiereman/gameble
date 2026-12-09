module Game
  module RarityLegend
    Figures = Data.define(:owned, :total)

    Row = Data.define(:rarity, :season, :overall, :copies)

    Legend = Data.define(:rows, :totals)

    NO_GAMES = [ 0, 0, 0, 0 ].freeze
    EVERY_RARITY = nil

    def self.sql
      <<~SQL.squish
        WITH current_season AS (#{Catalog::Relations.seasons.published.order(number: :desc).limit(1).select(:id).to_sql}),
             editions AS (
               SELECT card_seasons.rarity, card_seasons.card_id,
                      card_seasons.season_id = (SELECT id FROM current_season) AS this_season,
                      game_holdings.id IS NOT NULL AS held
                 FROM (#{Catalog::Relations.card_seasons.facts.rated.of_published_seasons.to_sql}) AS card_seasons
                 LEFT JOIN game_holdings ON game_holdings.card_season_id = card_seasons.id
                      AND game_holdings.player_id = :player_id AND game_holdings.quantity > 0
             )
        SELECT rarity AS tier,
               COUNT(DISTINCT card_id) FILTER (WHERE this_season AND held) AS season_owned,
               COUNT(DISTINCT card_id) FILTER (WHERE this_season) AS season_total,
               COUNT(DISTINCT card_id) FILTER (WHERE held) AS owned,
               COUNT(DISTINCT card_id) AS total
          FROM editions
         GROUP BY ROLLUP (rarity)
      SQL
    end
    private_class_method :sql

    def self.call(player, copies: TierCounts.call(player))
      rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, { player_id: player&.id } ]), "Game::RarityLegend")
      counts = rows.to_h { |tier, *figures| [ tier&.to_i, figures.map(&:to_i) ] }
      Legend.new(
        rows: Catalog::Rarity::TIERS.map { |tier, rarity| row(rarity, counts.fetch(tier, NO_GAMES), copies.fetch(tier)) },
        totals: row(nil, counts.fetch(EVERY_RARITY, NO_GAMES), copies.values.sum)
      )
    end

    def self.row(rarity, (season_owned, season_total, owned, total), copies)
      Row.new(rarity:, season: Figures.new(owned: season_owned, total: season_total), overall: Figures.new(owned:, total:), copies:)
    end
    private_class_method :row
  end
end
