module Game
  # The cards a duel freezes for a player: the places of the deck they chose, else of their most recently updated complete deck within the budget of the rules.
  module FrozenDeck
    extend Dry::Monads[:result]

    SIZE = Deck::REQUIRED
    Frozen = Data.define(:deck_token, :card_season_ids, :cards, :recipe) do
      def initialize(recipe: nil, **) = super
    end

    def self.for(player, deck_token: nil, rules: DuelRules.of_kind(:lanes))
      candidates = OwnedCandidates.call(player)
      decks = by_recency(player)
      decks = decks.where(token: deck_token.to_s) if deck_token
      over_budget = false
      decks.each do |deck|
        places = EffectiveDeck.for(deck, candidates)
        next unless EffectiveDeck.complete?(places)

        if cost(places.compact, candidates, rules) > rules.deck_budget
          over_budget = true
          next
        end
        return Success(Frozen.new(deck_token: deck.token, card_season_ids: places.compact, cards: values(places.compact, candidates, rules),
          recipe: (deck.recipe if deck.edited_at.nil?)))
      end
      Failure(over_budget ? :deck_over_budget : :deck_incomplete)
    end

    def self.cost(places, candidates, rules)
      by_id = candidates.index_by(&:card_season_id)
      places.sum { rules.cost(by_id.fetch(it).attack, by_id.fetch(it).defence) }
    end

    def self.by_recency(player)
      Deck.where(player_id: player.id).left_joins(:cards).group("game_decks.id")
        .order(Arel.sql("GREATEST(game_decks.updated_at, MAX(game_deck_cards.updated_at)) DESC NULLS LAST"), id: :desc)
    end

    def self.values(places, candidates, rules)
      by_id = candidates.index_by(&:card_season_id)
      places.map { rules::Card.new(attack: by_id.fetch(it).attack, defence: by_id.fetch(it).defence) }
    end
    private_class_method :values, :by_recency, :cost
  end
end
