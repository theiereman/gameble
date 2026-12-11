require "test_helper"
require "support/decks"

class Game::DeckTagsTest < ActiveSupport::TestCase
  include Decks

  setup do
    @player = accounts_players(:player)
  end

  def full_deck(name, cards)
    cards.reduce(new_deck(@player, name:)) { |deck, card| add_to_deck(deck, card) }
  end

  test "a last copy no other edition replaces leaves a hole in the deck that fields it" do
    cards = ranked_cards(@player, 8)
    full_deck("Vieux briscards", cards)

    tags = Game::DeckTags.call(@player)

    assert_equal [ "Vieux briscards" ], tags.fetch(cards.first).holes
    assert_equal [ "Vieux briscards" ], tags.fetch(cards.first).names
  end

  test "another owned edition of the game takes the place, so there is no hole" do
    cards = ranked_cards(@player, 8)
    full_deck("Vieux briscards", cards)
    other = second_editions([ cards.first ]).sole
    rank([ other ])
    hold(@player, other)

    assert_empty Game::DeckTags.call(@player).fetch(cards.first).holes
  end

  test "a copy among several leaves no hole, and a deck already incomplete is not newly broken" do
    cards = ranked_cards(@player, 8, quantity: 2)
    full_deck("Vieux briscards", cards)
    assert_empty Game::DeckTags.call(@player).fetch(cards.first).holes

    Game::Holding.where(player_id: @player.id).update_all(quantity: 1)
    Game::Holding.where(player_id: @player.id, card_season_id: cards.last).delete_all
    assert_empty Game::DeckTags.call(@player).fetch(cards.first).holes
  end
end
