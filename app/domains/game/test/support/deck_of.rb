module DeckOf
  # A deck of `size` ranked editions the player holds, each with its [ attack, defence ]; the deck.
  def deck_of(player, name: "Deck", size: 8, values: Array.new(size) { [ 3, 2 ] })
    ids = ranked_cards(player, values.size)
    ids.zip(values).each { |id, (attack, defence)| give_duel_values(id, attack:, defence:) }
    ids.reduce(new_deck(player, name:)) { |deck, id| add_to_deck(deck, id) }
  end

  # An empty deck of the player's that was never edited, named as saving one names it.
  def new_deck(player, name: nil)
    Game::SaveDeck.new.call(player:, name:, places: Array.new(Game::Deck::SLOTS.size)).value!.tap { it.update_columns(edited_at: nil) }
  end

  # Puts the edition in the deck's first free place; the deck.
  def add_to_deck(deck, card_season_id)
    taken = Game::DeckCard.where(deck_id: deck.id).pluck(:slot)
    slot = (Game::Deck::SLOTS.to_a - taken).first
    Game::DeckCard.create!(deck:, slot:, card_season_id:, card_id: card_of(card_season_id))
    deck
  end
end
