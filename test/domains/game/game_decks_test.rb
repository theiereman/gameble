require "test_helper"
require_relative "../../support/decks"
require_relative "../../support/game_packs"
require_relative "../../support/rake_tasks"

# The three game decks: made once for a new player, and in place of the alpha decks by the deploy step.
class Game::GameDecksTest < ActiveSupport::TestCase
  include Decks
  include GamePacks
  include RakeTasks

  setup do
    @player = accounts_players(:player)
    Game::Deck.where(player_id: @player.id).delete_all
  end

  def recipes(player = @player) = Game::Deck.where(player_id: player.id).order(:id).pluck(:recipe)

  test "creating them makes stars, cults and balanced once, with one event" do
    assert_difference -> { game_events(@player, Game::GameDecksCreated).size }, 1 do
      Game::CreateGameDecks.new.call(player: @player).value!
    end
    Game::CreateGameDecks.new.call(player: @player).value!

    assert_equal %w[stars cults balanced], recipes
    assert_equal [ "Stars", "Cults", "Balanced" ], Game::Deck.where(player_id: @player.id).order(:id).pluck(:name)
    assert_equal 1, game_events(@player, Game::GameDecksCreated).size
  end

  test "a new player has them" do
    Game::Handlers::PlayerRegistered.call(Accounts::PlayerRegistered.new(data: { player_id: accounts_players(:moderator).id }))

    assert_equal %w[stars cults balanced], recipes(accounts_players(:moderator))
  end

  test "the step releases the alpha reservations, deletes the alpha decks and creates the game decks, once" do
    card = ranked_cards(@player, 1).sole
    Game::Holding.where(player_id: @player.id, card_season_id: card).update_all(reserved: 1)
    deck = Game::Deck.create!(player_id: @player.id, name: "Old")
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: card, card_id: card_of(card), slot: 1)

    2.times { assert_empty Game::ReplaceAlphaDecks.new.call(player: @player).value! }

    assert_equal 0, reserved_of(@player, card)
    assert_equal %w[stars cults balanced], recipes
    assert_equal 0, Game::DeckCard.count { it.deck_id == deck.id }
  end

  test "the rake task runs the step for every player and reports what it skipped" do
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

  test "a game deck is built from the collection" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!

    places = Game::EffectiveDeck.for(Game::Deck.find_by!(player_id: @player.id, recipe: "stars"), Game::OwnedCandidates.call(@player))

    assert Game::EffectiveDeck.complete?(places)
  end
end
