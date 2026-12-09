require "test_helper"
require_relative "../../support/shooting_duels"

# The eight cards a player's duel freezes, and the eight the bot draws from the catalog.
class Game::PracticeDecksTest < ActiveSupport::TestCase
  include ShootingDuels

  setup { @lea = accounts_players(:player) }

  test "a player's effective deck is their most recently updated complete deck" do
    shooting_deck(@lea, name: "Older", values: Array.new(8) { [ 5, 3 ] })
    travel 1.hour
    newer = shooting_deck(@lea, name: "Newer", values: Array.new(8) { |index| [ (index % 10) + 1, 2 ] })

    frozen = Game::FrozenDeck.for(@lea).value!

    assert_equal newer.token, frozen.deck_token
    assert_equal (1..8).map { [ it, 2 ] }, frozen.cards.map { [ it.attack, it.defence ] }
    assert_equal Game::DeckCard.where(deck_id: newer.id).order(:slot).pluck(:card_season_id), frozen.card_season_ids
  end

  test "a deck edited later becomes the most recent" do
    older = shooting_deck(@lea, name: "Older")
    travel 1.hour
    shooting_deck(@lea, name: "Newer")
    travel 1.hour
    Game::DeckCard.where(deck_id: older.id, slot: 8).update_all(updated_at: Time.current)

    assert_equal older.token, Game::FrozenDeck.for(@lea).value!.deck_token
  end

  test "a deck with a card that has no duel attack is not a deck" do
    deck = shooting_deck(@lea)
    Catalog::CardSeason.where(id: Game::DeckCard.where(deck_id: deck.id, slot: 5).select(:card_season_id)).update_all(duel_attack: nil, duel_defence: nil)

    assert_equal Dry::Monads::Failure(:deck_incomplete), Game::FrozenDeck.for(@lea)
    assert_equal Dry::Monads::Failure(:deck_incomplete), Game::FrozenDeck.for(accounts_players(:moderator))
  end

  test "the bot's deck is eight distinct games within the budget, shields first" do
    shooting_deck(@lea, values: [ [ 9, 5 ], [ 8, 5 ], [ 10, 4 ], [ 7, 3 ], [ 6, 3 ], [ 5, 2 ], [ 4, 2 ], [ 3, 1 ] ])

    deck = Game::BotDeck.build(random: Random.new(1))

    assert_equal 8, deck.cards.size
    assert_operator deck.cards.sum { it.attack + it.defence }, :<=, Game::DuelRules.shooting::BUDGET
    assert_equal deck.cards.map(&:defence), deck.cards.map(&:defence).sort.reverse
    assert_equal 8, Catalog::CardSeason.where(id: deck.card_season_ids).distinct.count(:card_id)
    assert_nil deck.deck_token
  end

  test "a catalog with fewer than eight rankable games cannot build a bot deck" do
    Catalog::CardSeason.update_all(duel_attack: nil, duel_defence: nil)

    assert_raises(ArgumentError) { Game::BotDeck.build }
  end
end
