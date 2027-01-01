require "test_helper"
require "support/decks"

# Season decks: fifteen games of the season pool at most, each once, every one owned.
class Game::ArenaDeckOperationsTest < ActiveSupport::TestCase
  include Decks

  setup do
    @lea = accounts_players(:player)
    @owned = arena_editions(pool_appids(16)).values.first(16)
    hold_all(@lea, @owned)
    @card_ids = @owned.map { card_of(it) }
  end

  def save(card_ids, **) = Game::SaveArenaDeck.new.call(player: @lea, name: "Mine", card_ids:, **)

  test "a deck is refused for a game outside the pool, not owned, twice, or past fifteen" do
    stranger = card_of(ranked_cards(accounts_players(:moderator), 1).first)
    unowned = card_of(arena_editions([ pool_appids(17).last ]).values.first)
    cases = {
      [ stranger ] => :not_in_pool,
      [ unowned ] => :card_not_owned,
      [ @card_ids.first ] * 2 => :game_already_in_deck,
      @card_ids => :deck_too_large,
      [ "1" ] => :place_not_found
    }

    cases.each { |card_ids, code| assert_equal Dry::Monads::Failure(code), save(card_ids), code }
  end

  test "a deck holds a single legendary" do
    legendaries = Game::DuelRules.arena::Pool.entries.select { it.rarity == :legendary }.first(2).map(&:appid)
    editions = arena_editions(legendaries).values
    hold_all(@lea, editions - @owned)
    both = editions.map { card_of(it) }

    assert_equal Dry::Monads::Failure(:too_many_legendaries), save(both)
    assert_predicate save(both.first(1)), :success?
  end

  test "a name that is no text leaves the deck its default name" do
    assert_equal "Deck 1", Game::SaveArenaDeck.new.call(player: @lea, name: { "a" => "b" }, card_ids: []).value!.name
  end

  test "a deck saves, renames itself away from a taken name and is deleted" do
    first = save(@card_ids.first(15)).value!
    second = save(@card_ids.first(3)).value!

    assert_predicate first, :complete?
    assert_equal [ "Mine", "Mine 2" ], [ first.name, second.name ]

    updated = save(@card_ids.first(2), token: second.token).value!

    assert_equal [ second.id, 2 ], [ updated.id, updated.card_ids.size ]
    assert_equal "Mine 2", Game::DeleteArenaDeck.new.call(player: @lea, token: second.token).value!
    assert_equal Dry::Monads::Failure(:deck_not_found), Game::DeleteArenaDeck.new.call(player: @lea, token: second.token)
  end
end
