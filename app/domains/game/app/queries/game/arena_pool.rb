module Game
  # The season pool as published catalog games: each pool entry whose Steam game is in the catalog, by card id.
  module ArenaPool
    SOURCE_PREFIX = "steam:".freeze

    PoolCard = Data.define(:card_id, :entry) do
      delegate :family, :rarity, :cost, :attack, :defence, :power, :title, :appid, to: :entry
    end

    def self.call
      by_key = Catalog::PublishedCardIds.by_source_key(DuelRules.arena::Pool.entries.map { source_key(it.appid) })
      DuelRules.arena::Pool.entries.filter_map do |entry|
        card_id = by_key[source_key(entry.appid)]
        PoolCard.new(card_id:, entry:) if card_id
      end
    end

    # The pool cards of these Steam games in their order, without a card id for a game the catalog does not hold.
    def self.games(appids)
      in_catalog = call.index_by(&:appid)
      appids.map { in_catalog[it] || PoolCard.new(card_id: nil, entry: DuelRules.arena::Pool.of(it)) }
    end

    def self.by_card_id = call.index_by(&:card_id)

    def self.source_key(appid) = "#{SOURCE_PREFIX}#{appid}"
  end
end
