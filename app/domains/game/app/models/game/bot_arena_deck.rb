module Game
  # The practice bot's season deck: the best of one or two families, cheap and dear cards mixed, the strongest for their cost first.
  module BotArenaDeck
    CURVE = { 1 => 3, 2 => 3, 3 => 3, 4 => 3, 5 => 2, 6 => 1 }.freeze
    RARITY_WEIGHT = 0.4

    # A loadout meets another loadout: a deck of the bot's own would outclass it.
    def self.against(deck_token, random: Random.new)
      loadout = Loadouts.find(deck_token)
      loadout ? ArenaSnapshot.of(Loadouts.other_than(loadout, random:).games) : build(random:)
    end

    def self.build(random: Random.new)
      families = DuelRules.arena::FAMILIES.sample(random.rand(1..2), random:)
      sizes = families.one? ? [ 15 ] : [ 8, 7 ]
      picks = families.zip(sizes).flat_map { |family, size| best(DuelRules.arena::Pool.entries.select { it.family == family }, size) }
      ArenaSnapshot.of(ArenaPool.games(picks.map(&:appid)))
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
