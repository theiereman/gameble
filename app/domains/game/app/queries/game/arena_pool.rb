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

    def self.by_card_id = call.index_by(&:card_id)

    def self.family(source_key)
      return unless source_key.to_s.start_with?(SOURCE_PREFIX)

      DuelRules.arena::Pool.of(source_key.delete_prefix(SOURCE_PREFIX).to_i)&.family
    end

    def self.source_key(appid) = "#{SOURCE_PREFIX}#{appid}"
  end
end
