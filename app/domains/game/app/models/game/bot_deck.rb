module Game
  # The bot's deck: eight games drawn at random from the published catalog within the budget.
  module BotDeck
    POOL = 200
    Candidate = Data.define(:card_season_id, :attack, :defence) do
      def cost = DuelRules.of_kind(:lanes).cost(attack, defence)
    end

    def self.build(random: Random)
      picked = pick(candidates(random))
      raise ArgumentError, "the catalog holds no eight cards within the budget" if picked.size < FrozenDeck::SIZE

      FrozenDeck::Frozen.new(deck_token: nil, card_season_ids: picked.map(&:card_season_id),
        cards: picked.map { DuelRules.of_kind(:lanes)::Card.new(attack: it.attack, defence: it.defence) })
    end

    def self.pick(pool)
      floor = pool.map(&:cost).min || 0
      budget = DuelRules.of_kind(:lanes).deck_budget
      pool.each_with_object([]) do |card, picked|
        next if picked.size == FrozenDeck::SIZE || budget - card.cost < (FrozenDeck::SIZE - picked.size - 1) * floor

        picked << card
        budget -= card.cost
      end
    end

    def self.candidates(random)
      rows = Catalog::CardSeason.joins(:season).where(catalog_seasons: { status: "published" }).where.not(duel_attack: nil)
        .where.not(rarity: nil).pluck(:id, :card_id, :duel_attack, :duel_defence)
      rows.shuffle(random:).uniq { it[1] }.first(POOL).map { Candidate.new(card_season_id: it[0], attack: it[2], defence: it[3]) }
    end

    private_class_method :candidates
  end
end
