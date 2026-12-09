module Game
  module EarnedSetBacks
    KINDS = CardBacks::SET_KEYS.keys.freeze

    def self.earned_sql
      <<~SQL.squish
        SELECT DISTINCT sets.kind, sets.key, seasons.number, back_tier.tier
          FROM game_set_tiers AS earned
          JOIN (#{Catalog::Relations.sets.facts.to_sql}) AS sets ON sets.id = earned.set_id
          JOIN (#{Catalog::Relations.seasons.facts.to_sql}) AS seasons ON seasons.id = sets.season_id
          JOIN (#{Catalog::Relations.set_tiers.facts.to_sql}) AS complete ON complete.set_id = sets.id AND complete.tier = 'complete'
          JOIN (#{Catalog::Relations.set_tiers.facts.to_sql}) AS back_tier ON back_tier.set_id = sets.id AND back_tier.tier = earned.tier
         WHERE earned.player_id = :player_id
           AND sets.kind IN (:kinds)
           AND back_tier.required * 2 >= complete.required
           AND NOT EXISTS (
             SELECT 1 FROM (#{Catalog::Relations.set_tiers.facts.to_sql}) AS lower
              WHERE lower.set_id = sets.id AND lower.required < back_tier.required AND lower.required * 2 >= complete.required
           )
      SQL
    end
    private_class_method :earned_sql

    def self.call(player)
      rows(player).map { |kind, key, _| CardBacks.set_key(kind, key) }.uniq
    end

    def self.rows(player)
      sql = Catalog::Relations.sets.sanitize_sql_array([ earned_sql, { player_id: player.id, kinds: KINDS } ])
      Catalog::Relations.sets.connection.select_rows(sql, "Game::EarnedSetBacks")
        .map { |kind, key, number, tier| [ kind, key, Integer(number), tier ] }
        .select { |kind, key, _, _| CardBacks.find(CardBacks.set_key(kind, key)) }
    end
  end
end
