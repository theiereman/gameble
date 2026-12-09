module Game
  module PlayerDecks
    Listed = Data.define(:token, :name, :places, :made_by_game, :cost, :over_budget)

    def self.count(player)
      player ? Deck.where(player_id: player.id).count : 0
    end

    def self.room_left?(player) = count(player) < Capacity.limit(player, :deck)

    def self.fieldable?(player) = player ? DeckBuilder.fieldable?(OwnedCandidates.call(player)) : false

    def self.listing(player)
      return [] if player.nil?

      candidates = OwnedCandidates.call(player)
      costs = candidates.to_h { [ it.card_season_id, it.cost ] }
      Deck.where(player_id: player.id).order(:created_at, :id).map do |deck|
        places = EffectiveDeck.for(deck, candidates).compact.sort_by { [ -costs.fetch(it), it ] }
        cost = places.sum { costs.fetch(it) }
        Listed.new(token: deck.token, name: deck.name, places:, made_by_game: deck.recipe.present? && deck.edited_at.nil?, cost:,
          over_budget: cost > DeckBuilder.budget)
      end
    end
  end
end
