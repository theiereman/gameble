require "test_helper"
require "support/decks"
require "support/game_packs"

class Game::RebuildGameDecksTest < ActiveSupport::TestCase
  include Decks
  include GamePacks

  setup do
    @player = accounts_players(:player)
    Game::Deck.where(player_id: @player.id).delete_all
  end

  def deck_of(recipe) = Game::Deck.find_by!(player_id: @player.id, recipe:)

  def cards_of(deck) = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:card_season_id)

  def rebuild = Game::RebuildGameDecks.new.call(player: @player).value!

  def strong_cards(count)
    ids = ranked_cards(@player, count)
    give_duel_values(ids, attack: 10, defence: 1)
    ids
  end

  test "the unedited game decks are rewritten from the collection with one event, and the edited one is left" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    edited = deck_of("cults")
    edited.update!(edited_at: Time.current)
    kept = cards_of(edited)
    before = cards_of(deck_of("stars"))
    strong_cards(8)

    assert_difference -> { game_events(@player, Game::GameDecksRebuilt).size }, 1 do
      assert_empty rebuild.over_budget
    end

    assert_equal kept, cards_of(edited)
    assert_not_equal before, cards_of(deck_of("stars"))
    assert_equal 8, cards_of(deck_of("stars")).size
    assert_equal Game::DeckBuilder.call("balanced", Game::OwnedCandidates.call(@player)), cards_of(deck_of("balanced")).sort
    assert_equal %w[balanced stars], game_events(@player, Game::GameDecksRebuilt).sole.data.fetch(:recipes).sort
  end

  test "a game deck still under its first name takes the new one, in the language it was written in" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck_of("stars").update_columns(name: "Les stars")
    deck_of("cults").update_columns(name: "Mes murs")

    rebuild

    assert_equal "Attaque", deck_of("stars").name
    assert_equal "Mes murs", deck_of("cults").name
  end

  test "rebuilding twice gives the same decks and rewrites nothing the second time" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    strong_cards(8)
    rebuild
    after = Game::Deck.where(player_id: @player.id).order(:id).map { cards_of(it) }

    assert_no_difference -> { game_events(@player, Game::GameDecksRebuilt).size } do
      rebuild
    end

    assert_equal after, Game::Deck.where(player_id: @player.id).order(:id).map { cards_of(it) }
  end

  test "a recipe the collection can no longer field keeps its rows" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    rows = Game::Deck.where(player_id: @player.id).order(:id).map { cards_of(it) }
    Game::Holding.where(player_id: @player.id).update_all(quantity: 0)

    rebuild

    assert_equal rows, Game::Deck.where(player_id: @player.id).order(:id).map { cards_of(it) }
    assert_empty game_events(@player, Game::GameDecksRebuilt)
  end

  test "it reports the player's decks that are over budget, the rows of a recipe that cannot be fielded kept" do
    held = ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    give_duel_values(held, attack: 10, defence: 5)

    over = rebuild.over_budget

    assert_equal Game::Deck.where(player_id: @player.id).pluck(:token).sort, over.map(&:token).sort
  end
end
