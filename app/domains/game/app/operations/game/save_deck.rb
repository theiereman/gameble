module Game
  # Writes a deck as the editor holds it, its name and its eight places in one go; with no token it makes a new deck.
  # The deck stays within its budget and holds owned editions with duel values, each game once.
  class SaveDeck < Operation
    include DeckSteps

    def self.failure_message(code, **values) = super(code, budget: DeckBuilder.budget, **values)

    def call(player:, name:, places:, token: nil)
      player = step require_player(player)
      step eight_places(places)
      name = step chosen_name(name, new_deck: token.nil?)

      transaction do
        step lock_bank(player)
        deck = token.nil? ? nil : step(locked_deck(player, token))
        step room_left(player) unless deck
        candidates = OwnedCandidates.call(player)
        next deck if deck && deck.name == name && effective_places(deck, candidates) == places

        step admitted(player, places, candidates)
        deck ? saved(player, deck, name, places, candidates) : created(player, name || default_name(player), places, candidates)
      end
    end

    private

    def eight_places(places)
      valid = places.is_a?(Array) && places.size == Deck::SLOTS.size && places.all? { it.nil? || it.is_a?(Integer) }
      valid ? Success() : Failure(:place_not_found)
    end

    def chosen_name(name, new_deck:)
      return Success(nil) if new_deck && (name.nil? || (name.is_a?(String) && VisibleName.call(name).empty?))

      clean_deck_name(name)
    end

    def admitted(player, places, candidates)
      ids = places.compact
      holdings = TradeLocks.holdings(player.id, ids)
      by_id = candidates.index_by(&:card_season_id)
      (ids - by_id.keys).each do |id|
        step owned(holdings[id])
        step ranked(id)
      end
      cards = ids.map { by_id.fetch(it) }
      return Failure(:game_already_in_deck) if cards.map(&:card_id).uniq.size < cards.size

      cards.sum(&:cost) <= DeckBuilder.budget ? Success() : Failure(:over_budget)
    end

    def saved(player, deck, name, places, candidates)
      deck.update!(name: free_deck_name(player, name, except: deck))
      store_places(deck, places, candidates)
      step deck_published(DeckSaved, player, deck)
      deck
    end

    def created(player, name, places, candidates)
      deck = Deck.create!(player_id: player.id, name: free_deck_name(player, name), edited_at: Time.current)
      store_places(deck, places, candidates)
      step deck_published(DeckCreated, player, deck)
      deck
    end
  end
end
