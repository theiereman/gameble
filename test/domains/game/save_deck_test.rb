require "test_helper"
require_relative "../../support/decks"
require_relative "../../support/game_packs"

# Saving the editor's draft: the name and the places places in one go, a new deck when there is no token. Owned editions
# with duel values only, each game once, within the budget, a name of 1 to 24 characters, and no deck past the limit.
class Game::SaveDeckTest < ActiveSupport::TestCase
  include Decks
  include GamePacks

  setup do
    @player = accounts_players(:player)
    @deck = Game::CreateDeck.new.call(player: @player, name: "Vieux").value!
    @cards = ranked_cards(@player, 4)
  end

  def save(places, name: "Vieux", token: @deck.token, player: @player) = Game::SaveDeck.new.call(player:, token:, name:, places:)

  def places(*ids) = ids + [ nil ] * (Game::Deck::SLOTS.size - ids.size)

  def stored(deck = @deck) = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:slot, :card_season_id)

  def writes = Game::Deck.count + Game::DeckCard.count + Rails.configuration.event_store.read.count

  def assert_refused(code, &operation)
    assert_no_difference -> { writes } do
      assert_equal code, operation.call.failure
    end
  end

  test "a save stores the name and the places in order, with one event" do
    deck = save(places(@cards.second, @cards.first), name: "Nouveaux").value!

    assert_equal "Nouveaux", deck.reload.name
    assert_equal [ [ 1, @cards.second ], [ 2, @cards.first ] ], stored
    assert_not_nil deck.edited_at
    assert_equal [ { player_id: @player.id, deck_id: @deck.id } ], game_events(@player, Game::DeckSaved).map(&:data)
  end

  test "saving what is already saved writes nothing, and an emptied deck keeps no card" do
    save(places(@cards.first)).value!

    assert_no_difference -> { writes } do
      save(places(@cards.first)).value!
    end
    save(places).value!
    assert_empty stored
  end

  test "a name is cleaned, refused empty or too long, and a name taken in any case gets a number" do
    Game::CreateDeck.new.call(player: @player, name: "Confidentiels").value!

    assert_equal "Vieux briscards", save(places, name: " Vieux  briscards ").value!.name
    assert_refused(:deck_name_required) { save(places, name: "") }
    assert_refused(:deck_name_too_long) { save(places, name: "a" * 25) }
    assert_equal "CONFIDENTIELS 2", save(places, name: "CONFIDENTIELS").value!.name
  end

  test "a second edition of a game, a card past the budget, one not owned, one with no duel values and a bad list are refused" do
    second = second_editions([ @cards.first ]).sole
    hold(@player, second)
    rank([ second ])
    dear = ranked_cards(@player, 7)
    Catalog::CardSeason.where(id: dear).update_all(duel_attack: 10, duel_defence: 5)
    unranked = published_cards(1).last.sole
    hold(@player, unranked)
    stranger = published_cards(1).last.sole

    assert_refused(:game_already_in_deck) { save(places(@cards.first, second)) }
    assert_refused(:game_already_in_deck) { save(places(@cards.first, @cards.first)) }
    assert_refused(:over_budget) { save(places(*dear)) }
    assert_refused(:card_not_owned) { save(places(stranger)) }
    assert_refused(:not_yet_ranked) { save(places(unranked)) }
    assert_refused(:place_not_found) { save(places.first(7)) }
    assert_refused(:place_not_found) { save(places("1")) }
    assert_refused(:deck_not_found) { save(places, player: accounts_players(:moderator)) }

    save(places(second)).value!
    assert_equal [ [ 1, second ] ], stored
  end

  test "with no token a new deck is made with its places and a creation event, a blank name numbered, none past the limit" do
    deck = save(places(@cards.first), name: " ", token: nil).value!

    assert_equal "Deck 1", deck.name
    assert_equal [ [ 1, @cards.first ] ], stored(deck)
    assert_equal 2, game_events(@player, Game::DeckCreated).size
    assert_empty game_events(@player, Game::DeckSaved)

    save(places, name: "Trois", token: nil).value!
    assert_refused(:too_many_decks) { save(places, name: "Quatre", token: nil) }
  end

  test "a game deck saved unchanged stays made by the game, and its first change stores its cards" do
    ranked_cards(@player, 8)
    Game::Deck.where(player_id: @player.id).delete_all
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).where.not(recipe: nil).order(:id).first
    before = Game::EffectiveDeck.for(deck, Game::OwnedCandidates.call(@player))

    save(before, name: deck.name, token: deck.token).value!
    assert_nil deck.reload.edited_at

    save(before.values_at(1, 0, *2..11), name: deck.name, token: deck.token).value!
    assert_not_nil deck.reload.edited_at
    assert_equal before.compact.values_at(1, 0, *2...before.compact.size), stored(deck).map(&:last)
  end
end
