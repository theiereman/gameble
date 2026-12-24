module Game
  # The season pool as one player sees it: every pool game, and whether they own an edition of it.
  module ArenaCollection
    Entry = Data.define(:pool_card, :owned) do
      delegate :card_id, :family, :rarity, :cost, :attack, :defence, :power, :title, to: :pool_card
    end

    def self.call(player)
      pool = ArenaPool.call
      held = HeldGames.call(player.id, card_ids: pool.map(&:card_id))
      pool.map { Entry.new(pool_card: it, owned: held.key?(it.card_id)) }
    end

    def self.owned_card_ids(player) = call(player).select(&:owned).map(&:card_id)
  end
end
