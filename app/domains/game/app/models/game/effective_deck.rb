module Game
  # The places a deck fields: a deck keeps its stored cards while the player owns them.
  class EffectiveDeck
    def self.for(deck, candidates)
      new(deck, candidates).places
    end

    def self.complete?(places) = places.first(Deck::REQUIRED).none?(&:nil?)

    def initialize(deck, candidates)
      @deck = deck
      @candidates = candidates
    end

    def places
      stored = DeckCard.where(deck_id: @deck.id).order(:slot).pluck(:slot, :card_season_id, :card_id).to_h { |slot, id, card_id| [ slot, [ id, card_id ] ] }
      kept = @candidates.select { |card| stored.values.any? { it.first == card.card_season_id } }
      spent = kept.sum(&:cost)
      Deck::SLOTS.map do |slot|
        next unless stored[slot]

        place = placed(*stored[slot], DeckBuilder.budget - spent)
        spent += @candidates.find { it.card_season_id == place }.cost if place && kept.none? { it.card_season_id == place }
        place
      end
    end

    private

    # A stored card no longer owned gives its place to the lowest edition of its game that still fits the budget.
    def placed(card_season_id, card_id, room)
      editions = @candidates.select { it.card_id == card_id }
      return card_season_id if editions.any? { it.card_season_id == card_season_id }

      editions.select { it.cost <= room }.min_by(&:card_season_id)&.card_season_id
    end
  end
end
