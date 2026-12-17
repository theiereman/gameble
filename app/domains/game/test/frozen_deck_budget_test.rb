require "test_helper"
require "support/live_duels"

# A deck is priced under the rules of the duel it enters.
class Game::FrozenDeckBudgetTest < ActiveSupport::TestCase
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @rules = Game::DuelRules.of_kind(:lanes)
  end

  test "a deck that costs more than the budget is refused as over budget" do
    deck_of(@lea, values: Array.new(8) { [ 8, 4 ] })

    assert_equal Dry::Monads::Failure(:deck_over_budget), Game::FrozenDeck.for(@lea, rules: @rules)
  end

  test "the deck the player chose is refused when over budget while another fits" do
    dear = deck_of(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    assert_equal Dry::Monads::Failure(:deck_over_budget), Game::FrozenDeck.for(@lea, deck_token: dear.token, rules: @rules)
  end

  test "with none chosen the most recent deck that fits is frozen, however recent an over-budget one is" do
    fitting = deck_of(@lea, name: "Fitting", values: Array.new(8) { [ 5, 3 ] })
    travel 1.hour
    deck_of(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    assert_equal fitting.token, Game::FrozenDeck.for(@lea, rules: @rules).value!.deck_token
  end

  test "a player with no complete deck is incomplete, not over budget" do
    assert_equal Dry::Monads::Failure(:deck_incomplete), Game::FrozenDeck.for(@lea, rules: @rules)
  end

  test "the deck is frozen once it fits" do
    deck = deck_of(@lea, values: Array.new(8) { [ 8, 4 ] })
    give_duel_values(Game::DeckCard.where(deck_id: deck.id).select(:card_season_id), attack: 5, defence: 3)

    assert_equal deck.token, Game::FrozenDeck.for(@lea, rules: @rules).value!.deck_token
  end

  test "the listing says which decks are over budget, stored nowhere" do
    deck_of(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    listed = Game::PlayerDecks.listing(@lea).first

    assert_equal [ 104, true ], [ listed.cost, listed.over_budget ]
  end
end
