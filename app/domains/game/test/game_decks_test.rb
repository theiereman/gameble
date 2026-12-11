require "test_helper"
require "support/decks"
require "support/game_packs"
require "support/rake_tasks"

# The three game decks: made once for a new player, and in place of the alpha decks by the deploy step.
class Game::GameDecksTest < ActiveSupport::TestCase
  include Decks
  include GamePacks
  include RakeTasks
  include ActiveJob::TestHelper

  setup do
    @player = accounts_players(:player)
    Game::Deck.where(player_id: @player.id).delete_all
  end

  def recipes(player = @player) = Game::Deck.where(player_id: player.id).order(:id).pluck(:recipe)

  test "creating them makes stars, cults and balanced once, with one event" do
    ranked_cards(@player, 8)
    assert_difference -> { game_events(@player, Game::GameDecksCreated).size }, 1 do
      Game::CreateGameDecks.new.call(player: @player).value!
    end
    Game::CreateGameDecks.new.call(player: @player).value!

    assert_equal %w[stars cults balanced], recipes
    assert_equal [ "Attack", "Defence", "Balanced" ], Game::Deck.where(player_id: @player.id).order(:id).pluck(:name)
    assert_equal 1, game_events(@player, Game::GameDecksCreated).size
  end

  test "a new player with no collection to field a deck has none" do
    Game::Handlers::PlayerRegistered.call(Accounts::PlayerRegistered.new(data: { player_id: accounts_players(:moderator).id }))

    assert_empty recipes(accounts_players(:moderator))
  end

  test "the step releases the alpha reservations, deletes the alpha decks and creates the game decks with their cards, once" do
    ranked_cards(@player, 8)
    card = ranked_cards(@player, 1).sole
    Game::Holding.where(player_id: @player.id, card_season_id: card).update_all(reserved: 1)
    deck = Game::Deck.create!(player_id: @player.id, name: "Old")
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: card, card_id: card_of(card), slot: 1)

    2.times { assert_empty Game::ReplaceAlphaDecks.new.call(player: @player).value! }

    assert_equal 0, reserved_copies_of(@player, card)
    assert_equal %w[stars cults balanced], recipes
    assert_equal 0, Game::DeckCard.count { it.deck_id == deck.id }
    assert_equal [ 9, 9, 9 ], Game::Deck.where(player_id: @player.id).map { Game::DeckCard.where(deck_id: it.id).count }
  end

  test "the rake task runs the step for every player and reports what it skipped" do
    ranked_cards(@player, 8)
    card = ranked_cards(@player, 1).sole
    Game::Holding.where(player_id: @player.id, card_season_id: card).update_all(reserved: 0)
    deck = Game::Deck.create!(player_id: @player.id, name: "Old")
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: card, card_id: card_of(card), slot: 1)
    rake_task("game:replace_alpha_decks")

    out, = capture_io { rake_task("game:replace_alpha_decks").execute }

    assert_match(/1 holding\(s\) skipped/, out)
    assert_equal %w[stars cults balanced], recipes
  end

  test "an edited deck keeps its cards, and a card no longer owned gives way to the lowest fitting edition of its game" do
    first, other = ranked_cards(@player, 2)
    second = second_editions([ first ]).sole
    hold(@player, second)
    rank([ second ])
    deck = Game::Deck.create!(player_id: @player.id, name: "Mine", recipe: "stars", edited_at: Time.current)
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: first, card_id: card_of(first), slot: 1)
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: other, card_id: card_of(other), slot: 2)
    Game::Holding.where(player_id: @player.id, card_season_id: first).update_all(quantity: 0)

    places = Game::EffectiveDeck.for(deck, Game::OwnedCandidates.call(@player))

    assert_equal [ second, other ], places.first(2)
    assert_equal [ nil ] * 6, places.last(6)
    assert_not Game::EffectiveDeck.complete?(places)
  end

  test "a game deck stores its eight cards once and keeps them when the collection grows" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.find_by!(player_id: @player.id, recipe: "stars")
    stored = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:card_season_id)
    ranked_cards(@player, 3)

    places = Game::EffectiveDeck.for(deck, Game::OwnedCandidates.call(@player))

    assert_equal 8, stored.size
    assert_equal stored, places.compact
  end

  test "a player whose collection cannot field a deck gets none" do
    Game::Holding.where(player_id: @player.id).update_all(quantity: 0)

    assert_not Game::CreateGameDecks.new.call(player: @player).value!
    assert_empty recipes
  end

  test "editing a game deck takes its game label away" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.find_by!(player_id: @player.id, recipe: "stars")

    places = Game::EffectiveDeck.for(deck, Game::OwnedCandidates.call(@player))
    Game::SaveDeck.new.call(player: @player, token: deck.token, name: deck.name, places: [ nil, *places.drop(1) ]).value!

    assert_not_nil deck.reload.edited_at
  end

  def opened_a_pack(player = @player) = Game::Handlers::GameDecks.call(Game::PackOpened.new(data: { player_id: player.id, pack_id: 0 }))

  def settle_jobs = perform_enqueued_jobs { yield }

  test "a player who comes to own eight fieldable games gets the three decks once, even after deleting them" do
    Game::PlayerState.insert({ player_id: @player.id }, unique_by: :player_id)
    Game::Holding.where(player_id: @player.id).update_all(quantity: 0)
    ranked_cards(@player, 7)
    settle_jobs { opened_a_pack }
    assert_empty recipes

    ranked_cards(@player, 1)
    settle_jobs { opened_a_pack }
    assert_equal %w[stars cults balanced], recipes
    assert_not_nil Game::PlayerState.find_by!(player_id: @player.id).game_decks_created_at

    ranked_cards(@player, 8)
    settle_jobs { opened_a_pack }
    assert_equal 1, game_events(@player, Game::GameDecksCreated).size

    Game::Deck.where(player_id: @player.id).delete_all
    ranked_cards(@player, 8)
    assert_no_enqueued_jobs { opened_a_pack }
    assert_empty recipes
  end

  test "the deploy step marks the player so the decks are not made again" do
    Game::PlayerState.insert({ player_id: @player.id }, unique_by: :player_id)
    ranked_cards(@player, 8)
    Game::ReplaceAlphaDecks.new.call(player: @player).value!
    Game::Deck.where(player_id: @player.id).delete_all

    assert_not Game::CreateGameDecks.new.call(player: @player).value!
    assert_empty recipes
  end

  test "a player still holding alpha decks is not marked, so the deploy step still creates the game decks" do
    ranked_cards(@player, 8)
    Game::Deck.create!(player_id: @player.id, name: "Old")

    assert_not Game::CreateGameDecks.new.call(player: @player).value!
    Game::ReplaceAlphaDecks.new.call(player: @player).value!

    assert_equal %w[stars cults balanced], recipes
  end
end
