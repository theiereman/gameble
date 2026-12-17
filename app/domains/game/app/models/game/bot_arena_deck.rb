module Game
  # The practice bot's season deck: the best of one or two families, cheap and dear cards mixed, the strongest for their cost first.
  module BotArenaDeck
    CURVE = { 1 => 3, 2 => 3, 3 => 3, 4 => 3, 5 => 2, 6 => 1 }.freeze
    RARITY_WEIGHT = 0.15

    BotCard = Data.define(:entry, :card_id) do
      delegate :appid, :family, :rarity, :cost, :attack, :defence, :power, to: :entry
    end

    def self.build(random: Random.new)
      families = DuelRules.arena::FAMILIES.sample(random.rand(1..2), random:)
      card_ids = ArenaPool.call.to_h { [ it.appid, it.card_id ] }
      sizes = families.one? ? [ 15 ] : [ 8, 7 ]
      picks = families.zip(sizes).flat_map { |family, size| best(DuelRules.arena::Pool.entries.select { it.family == family }, size) }
      ArenaSnapshot.of(picks.map { BotCard.new(entry: it, card_id: card_ids[it.appid]) })
    end

    def self.best(entries, size)
      ranked = entries.sort_by { -((it.attack + it.defence).fdiv(it.cost) + (DuelRules.arena::RARITIES.index(it.rarity) * RARITY_WEIGHT)) }
      wanted = CURVE.dup
      curve = ranked.select do |entry|
        step = [ entry.cost, CURVE.keys.max ].min
        next false unless wanted.fetch(step, 0).positive?

        wanted[step] -= 1
      end
      (curve + (ranked - curve)).first(size)
    end
    private_class_method :best
  end
end
