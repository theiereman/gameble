module Game
  module CollectionTiles
    def self.call(player, season)
      return Catalog::Relations.card_seasons.of_season(season.id).rated if player.nil?

      Catalog::Relations.card_seasons.rated.where(Catalog::Relations.card_seasons.arel_table[:id].in(Arel.sql(showing_sql(player, season))))
    end

    def self.showing_sql(player, season)
      sql = <<~SQL.squish
        SELECT DISTINCT ON (editions.card_id) editions.id
          FROM (#{Catalog::Relations.card_seasons.facts.rated.to_sql}) AS editions
          LEFT JOIN game_holdings ON game_holdings.card_season_id = editions.id
           AND game_holdings.player_id = :player_id AND game_holdings.quantity > 0
         WHERE (editions.season_id = :season_id OR game_holdings.id IS NOT NULL)
         ORDER BY editions.card_id, game_holdings.id IS NULL, #{HeldGames::EDITION_ORDER}
      SQL
      Holding.sanitize_sql_array([ sql, { player_id: player.id, season_id: season.id } ])
    end
    private_class_method :showing_sql
  end
end
