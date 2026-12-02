require "test_helper"
require_relative "../../support/decks"
require_relative "../../support/rake_tasks"

# game:release_deck_reservations lowers `reserved` by one for each edition a player's decks hold, once however many decks
# hold it, and reports the holdings already at 0.
class Game::ReleaseDeckReservationsTest < ActiveSupport::TestCase
  include Decks
  include RakeTasks

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
  end

  def decked(player, *card_season_ids, decks: 1)
    Array.new(decks) do |index|
      deck = Game::Deck.create!(player_id: player.id, name: "Deck #{player.id}-#{index}-#{Game::Deck.count}")
      card_season_ids.each_with_index do |card_season_id, slot|
        Game::DeckCard.create!(deck_id: deck.id, card_season_id:, card_id: card_of(card_season_id), slot: slot + 1)
      end
    end
  end

  test "an edition in two decks is lowered once, a holding at 0 is left and reported, another player's holdings are untouched" do
    normal, drifted, other = ranked_cards(@player, 3)
    Game::Holding.where(player_id: @player.id, card_season_id: normal).update_all(quantity: 3, reserved: 2)
    decked(@player, normal, drifted, decks: 2)
    Game::Holding.where(player_id: @player.id, card_season_id: drifted).update_all(reserved: 0)
    Game::Holding.where(player_id: @player.id, card_season_id: other).update_all(reserved: 1)

    skipped = Game::ReleaseDeckReservations.call

    assert_equal 1, reserved_of(@player, normal)
    assert_equal 0, reserved_of(@player, drifted)
    assert_equal 1, reserved_of(@player, other)
    assert_equal [ Game::ReleaseDeckReservations::Skipped.new(player_id: @player.id, card_season_id: drifted) ], skipped
  end

  test "the rake task runs the step and prints what it skipped" do
    card = ranked_cards(@player, 1).sole
    Game::Holding.where(player_id: @player.id, card_season_id: card).update_all(reserved: 1)
    decked(@player, card)
    rake_task("game:release_deck_reservations")

    out, = capture_io { rake_task("game:release_deck_reservations").execute }

    assert_equal 0, reserved_of(@player, card)
    assert_match(/0 holding\(s\) skipped/, out)
  end
end
