require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/decks"

# Creating, renaming and deleting a player's decks: as many as their capacity, a name of 1 to 24 characters unique to the player
# whatever its case; each change writes one event, a refusal or a change already made writes nothing.
class Game::DeckOperationsTest < ActiveSupport::TestCase
  include GamePacks
  include Decks

  setup do
    @player = accounts_players(:player)
  end

  def create(name: nil, recipe: nil, copy: nil, player: @player) = Game::CreateDeck.new.call(player:, name:, recipe:, copy:)

  def rename(token, name, player: @player) = Game::RenameDeck.new.call(player:, token:, name:)

  def delete(token, player: @player) = Game::DeleteDeck.new.call(player:, token:)

  def add(token, card_season_id, player: @player) = Game::AddCardToDeck.new.call(player:, token:, card_season_id:)

  def writes = Game::Deck.count + Game::DeckCard.count + Rails.configuration.event_store.read.count

  def assert_refused(code, &operation)
    assert_no_difference -> { writes } do
      assert_equal code, operation.call.failure
    end
  end

  test "a deck with no name is named Deck and the lowest number its player does not use, with one event" do
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 1)
    first = create.value!
    create(name: "deck 3").value!

    assert_equal [ "Deck 1", @player.id ], [ first.name, first.player_id ]
    assert_match(/\A[1-9A-HJ-NP-Za-km-z]{24}\z/, first.token)
    assert_equal "Deck 2", create(name: "  ").value!.name
    assert_equal "Deck 4", create.value!.name
    assert_equal [ { player_id: @player.id, deck_id: first.id } ], game_events(@player, Game::DeckCreated).first(1).map(&:data)
  end

  test "a name is cleaned as a set's is, and refused empty, over 24 characters or used by another deck of the player" do
    assert_equal "Vieux briscards", create(name: " Vieux  briscards​ ").value!.name
    assert create(name: "é" * 24).success?

    assert_refused(:deck_name_too_long) { create(name: "a" * 25) }
    assert_refused(:deck_name_required) { create(name: 42) }
    assert create(name: "Vieux briscards", player: accounts_players(:moderator)).success?
  end

  test "a taken name, in any case, gets the lowest free number, the base cut to stay within the limit" do
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 2)
    create(name: "Vieux").value!

    assert_equal "VIEUX 2", create(name: "VIEUX").value!.name
    assert_equal "vieux 3", create(name: "vieux").value!.name
    long = "é" * 24
    create(name: long).value!
    assert_equal "#{"é" * 22} 2", create(name: long).value!.name
  end

  test "a recipe stocks a deck with its built eight and the game's name, a copy keeps the source's places, both edited and with one event" do
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 2)
    ranked_cards(@player, 8)

    stars = create(recipe: "stars").value!
    copy = create(copy: stars.token).value!

    assert_equal [ "Stars", "Stars 2" ], [ stars.name, copy.name ]
    assert_equal [ nil, nil ], [ stars.recipe, copy.recipe ]
    assert_not_nil stars.edited_at
    assert_equal 8, Game::DeckCard.where(deck_id: stars.id).count
    assert_equal Game::DeckCard.where(deck_id: stars.id).order(:slot).pluck(:slot, :card_season_id), Game::DeckCard.where(deck_id: copy.id).order(:slot).pluck(:slot, :card_season_id)
    assert_equal 2, game_events(@player, Game::DeckCreated).size
  end

  test "a recipe with no deck to build, a copy of an empty deck and a foreign copy are refused" do
    ranked_cards(@player, 3)
    empty = create.value!

    assert_refused(:no_deck) { create(recipe: "stars") }
    assert_refused(:no_deck) { create(copy: empty.token) }
    assert_refused(:deck_not_found) { create(copy: "1" * 24) }
  end

  test "a fourth deck is refused at the free limit" do
    3.times { create.value! }

    assert_refused(:too_many_decks) { create }
  end

  test "a rename writes the new name and one event; the same name writes nothing; a refused name leaves the saved one" do
    deck = create(name: "Vieux").value!
    other = create(name: "Confidentiels").value!

    assert_no_difference -> { writes } do
      assert_equal "Vieux", rename(deck.token, " Vieux ").value!.name
    end
    assert_equal "vieux", rename(deck.token, "vieux").value!.name
    assert_equal [ { player_id: @player.id, deck_id: deck.id } ], game_events(@player, Game::DeckRenamed).map(&:data)
    assert_refused(:deck_name_required) { rename(deck.token, "") }
    assert_refused(:deck_name_too_long) { rename(deck.token, "a" * 25) }
    assert_equal "CONFIDENTIELS 2", rename(deck.token, "CONFIDENTIELS").value!.name
    assert_refused(:deck_not_found) { rename(other.token, "Autre", player: accounts_players(:moderator)) }
    assert_equal "CONFIDENTIELS 2", deck.reload.name
  end

  test "a deletion drops the deck and its cards, leaves reserved alone, and writes one event" do
    alone, shared, last = ranked_cards(@player, 3)
    deck = create.value!
    other = create.value!
    [ alone, shared, last ].each { add(deck.token, it).value! }
    add(other.token, shared).value!

    assert_equal deck.name, delete(deck.token).value!

    assert_not Game::Deck.exists?(deck.id)
    assert_equal [ shared ], Game::DeckCard.pluck(:card_season_id)
    assert_equal [ 0, 0, 0 ], [ alone, shared, last ].map { reserved_of(@player, it) }
    assert_equal [ { player_id: @player.id, deck_id: deck.id } ], game_events(@player, Game::DeckDeleted).map(&:data)
  end

  test "another player's deck, or a token that is no string, is not found" do
    deck = create.value!

    assert_refused(:deck_not_found) { delete(deck.token, player: accounts_players(:moderator)) }
    assert_refused(:deck_not_found) { delete([ deck.token ]) }
  end

  test "no player, an unsaved, a banned or a deleted one is refused by every operation" do
    token = create.value!.token
    card_season_id = catalog_card_seasons(:portal_one).id
    deleted = accounts_players(:moderator)
    deleted.update_columns(deleted_at: Time.current, steam_id: nil)

    [ nil, Accounts::Player.new, accounts_players(:banned), deleted ].each do |player|
      assert_refused(:player_required) { create(player:) }
      assert_refused(:player_required) { rename(token, "Autre", player:) }
      assert_refused(:player_required) { add(token, card_season_id, player:) }
      assert_refused(:player_required) { Game::RemoveCardFromDeck.new.call(player:, token:, card_season_id:) }
      assert_refused(:player_required) { delete(token, player:) }
    end
  end
end
