module Game
  # Moves the card at one place of a deck to another, the cards between shifting by one.
  class MoveDeckCard < Operation
    include DeckSteps

    def call(player:, token:, from:, to:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        deck = step locked_deck(player, token)
        step place_number(from)
        step place_number(to)
        candidates = OwnedCandidates.call(player)
        places = effective_places(deck, candidates)
        next places if from == to

        places.insert(to - 1, places.delete_at(from - 1))
        store_places(deck, places, candidates)
        step deck_published(DeckCardMoved, player, deck, from:, to:)
        places
      end
    end
  end
end
