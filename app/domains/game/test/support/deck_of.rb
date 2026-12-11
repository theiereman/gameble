module DeckOf
  # A deck of `size` ranked editions the player holds, each with its [ attack, defence ]; the deck.
  def deck_of(player, name: "Deck", size: 8, values: Array.new(size) { [ 3, 2 ] })
    ids = ranked_cards(player, values.size)
    ids.zip(values).each { |id, (attack, defence)| give_duel_values(id, attack:, defence:) }
    deck = Game::CreateDeck.new.call(player:, name:).value!
    ids.each.with_index(1) { |id, slot| Game::DeckCard.create!(deck:, slot:, card_season_id: id, card_id: card_of(id)) }
    deck
  end
end
