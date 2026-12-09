require "test_helper"
require_relative "../../support/shooting_duels"

# A deck is priced under the rules of the duel it enters.
class Game::FrozenDeckBudgetTest < ActiveSupport::TestCase
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @rules = Game::DuelRules.in_force
  end

  test "a deck that costs more than the budget is refused as over budget" do
    shooting_deck(@lea, values: Array.new(8) { [ 8, 4 ] })

    assert_equal Dry::Monads::Failure(:deck_over_budget), Game::FrozenDeck.for(@lea, rules: @rules)
  end

  test "the deck the player chose is refused when over budget while another fits" do
    dear = shooting_deck(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    assert_equal Dry::Monads::Failure(:deck_over_budget), Game::FrozenDeck.for(@lea, deck_token: dear.token, rules: @rules)
  end

  test "with none chosen the most recent deck that fits is frozen, however recent an over-budget one is" do
    fitting = shooting_deck(@lea, name: "Fitting", values: Array.new(8) { [ 5, 3 ] })
    travel 1.hour
    shooting_deck(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    assert_equal fitting.token, Game::FrozenDeck.for(@lea, rules: @rules).value!.deck_token
  end

  test "a player with no complete deck is incomplete, not over budget" do
    assert_equal Dry::Monads::Failure(:deck_incomplete), Game::FrozenDeck.for(@lea, rules: @rules)
  end

  test "the deck is frozen once it fits" do
    deck = shooting_deck(@lea, values: Array.new(8) { [ 8, 4 ] })
    Catalog::CardSeason.where(id: Game::DeckCard.where(deck_id: deck.id).select(:card_season_id)).update_all(duel_attack: 5, duel_defence: 3)

    assert_equal deck.token, Game::FrozenDeck.for(@lea, rules: @rules).value!.deck_token
  end

  test "the listing says which decks are over budget, stored nowhere" do
    shooting_deck(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })

    listed = Game::PlayerDecks.listing(@lea).first

    assert_equal [ 96, true ], [ listed.cost, listed.over_budget ]
  end
end
