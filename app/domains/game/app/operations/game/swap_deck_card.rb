module Game
  # Puts an owned edition in one place of a deck, or empties the place; the deck stays within its budget and holds each game once.
  class SwapDeckCard < Operation
    include DeckSteps

    def call(player:, token:, slot:, card_season_id:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        deck = step locked_deck(player, token)
        step place_number(slot)
        candidates = OwnedCandidates.call(player)
        places = effective_places(deck, candidates)
        next places if places[slot - 1] == card_season_id

        step admitted(player, card_season_id, candidates, places, slot) if card_season_id
        places[slot - 1] = card_season_id
        store_places(deck, places, candidates)
        step deck_published(DeckCardSwapped, player, deck, slot:, card_season_id:)
        places
      end
    end

    private

    def admitted(player, card_season_id, candidates, places, slot)
      holding = TradeLocks.holdings(player.id, [ card_season_id ])[card_season_id]
      step owned(holding)
      step ranked(card_season_id)
      by_id = candidates.index_by(&:card_season_id)
      incoming = by_id.fetch(card_season_id)
      kept = places.each_with_index.filter_map { |id, index| by_id[id] if id && index != slot - 1 }
      step Failure(:game_already_in_deck) if kept.any? { it.card_id == incoming.card_id }
      within_budget(kept, incoming)
    end
  end
end
