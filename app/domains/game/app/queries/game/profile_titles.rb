module Game
  module ProfileTitles
    Title = Data.define(:kind, :key, :params, :rank, :season_number)

    RANK_OF_TIER = { "bronze" => "apprentice", "silver" => "adept", "gold" => "master" }.freeze
    RANKS = [ *Catalog::TierTable::RANKS, Catalog::TierTable::COMPLETE ].freeze

    def self.titles_sql
      <<~SQL.squish
        SELECT DISTINCT ON (titled.player_id, sets.kind, sets.key, titled.rank) titled.player_id, sets.kind, sets.key, sets.params, titled.rank, seasons.number
          FROM (SELECT player_id, set_id, CASE tier #{RANK_OF_TIER.map { |tier, rank| "WHEN '#{tier}' THEN '#{rank}'" }.join(" ")} ELSE tier END AS rank
                  FROM game_set_tiers WHERE player_id IN (:player_ids)) AS titled
          JOIN (#{Catalog::Relations.sets.facts.to_sql}) AS sets ON sets.id = titled.set_id
          JOIN (#{Catalog::Relations.seasons.facts.to_sql}) AS seasons ON seasons.id = sets.season_id
         ORDER BY titled.player_id, sets.kind, sets.key, titled.rank, seasons.number DESC
      SQL
    end
    private_class_method :titles_sql

    def self.call(player)
      for_players([ player ]).fetch(player.id, [])
    end

    def self.for_players(players)
      rows = SetTier.connection.select_rows(SetTier.sanitize_sql_array([ titles_sql, { player_ids: players.map(&:id) } ]), "Game::ProfileTitles")
      rows.group_by(&:first).transform_values do |player_rows|
        titles = player_rows.map { |_, kind, key, params, rank, number| Title.new(kind:, key:, params: JSON.parse(params), rank:, season_number: number) }
        titles.sort_by { |title| [ -RANKS.index(title.rank), -title.season_number, title.kind, title.key ] }
      end
    end
  end
end
