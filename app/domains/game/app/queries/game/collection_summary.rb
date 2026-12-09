module Game
  module CollectionSummary
    Summary = Data.define(:distinct_cards, :complete_sets)
    NONE = Summary.new(distinct_cards: 0, complete_sets: 0)
    PUBLISHED = Object.new.freeze
    private_constant :PUBLISHED

    def self.sql
      <<~SQL.squish
        SELECT
          (SELECT COUNT(*) FROM (#{HeldGames.held_sql}) AS held) AS distinct_cards,
          (SELECT COUNT(*) FROM (
             SELECT memberships.set_id FROM (#{Catalog::Relations.set_memberships.facts.to_sql}) AS memberships
               JOIN (#{Catalog::Relations.sets.facts.to_sql}) AS sets ON sets.id = memberships.set_id
               JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS members ON members.id = memberships.card_season_id
               LEFT JOIN (#{HeldGames.held_sql}) AS held ON held.card_id = members.card_id
              WHERE sets.season_id = :season_id
              GROUP BY memberships.set_id
             HAVING COUNT(*) = COUNT(held.card_id)) AS complete) AS complete_sets
      SQL
    end
    private_class_method :sql

    def self.call(player, season: PUBLISHED)
      return NONE if player.nil?

      season = Catalog::PublishedSeason.call if season.equal?(PUBLISHED)
      return NONE if season.nil?

      row = Holding.connection.select_one(Holding.sanitize_sql_array([ sql, { player_id: player.id, season_id: season.id } ]), "Game::CollectionSummary")
      Summary.new(distinct_cards: row["distinct_cards"].to_i, complete_sets: row["complete_sets"].to_i)
    end
  end
end
