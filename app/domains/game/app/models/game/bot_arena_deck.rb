module Game
  # The practice bot's season deck, as strong as the one it meets: another loadout against a loadout, else a counterpart of
  # each card, of the same rarity and the nearest cost, every family traded for another one.
  module BotArenaDeck
    def self.against(deck, random: Random.new)
      loadout = Loadouts.find(deck.deck_token)
      games = loadout ? Loadouts.other_than(loadout, random:).games : counterparts(deck.cards, random)
      ArenaSnapshot.of(games)
    end

    def self.counterparts(cards, random)
      pool = DuelRules.arena::Pool
      traded = traded_families(random)
      picked = cards.map { pool.of(it.fetch("appid")) }.each_with_object([]) do |card, picks|
        alike = pool.entries.select { it.family == traded.fetch(card.family) && it.rarity == card.rarity } - picks
        picks << alike.shuffle(random:).min_by { (it.cost - card.cost).abs }
      end
      ArenaPool.games(picked.map(&:appid))
    end

    # Each family leads to the next one of a shuffled ring, so none leads to itself.
    def self.traded_families(random)
      ring = DuelRules.arena::FAMILIES.shuffle(random:)
      ring.zip(ring.rotate).to_h
    end
    private_class_method :counterparts, :traded_families
  end
end
