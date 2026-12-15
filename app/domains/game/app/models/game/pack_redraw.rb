module Game
  module PackRedraw
    def self.call(packs, pool:, random: SecureRandom)
      stale = packs.reject { |pack| pack.season_id == pool.season_id }
      tiers = Catalog::CardSeasonTiers.call(stale.flat_map(&:card_season_ids))
      capsule_odds = PixelPlay.odds_by_pack(stale)
      stale.index_with do |pack|
        cards = if capsule_odds[pack.id]
          Draw.pack(odds: capsule_odds.fetch(pack.id), size: pack.card_season_ids.size, random:, pool:)
        else
          Draw.in_tiers(pack.card_season_ids.map { tiers.fetch(it) }, random:, pool:)
        end
        { season_id: pool.season_id, card_season_ids: cards }
      end
    end
  end
end
