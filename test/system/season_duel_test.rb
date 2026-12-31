require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/presences"
require_relative "../support/decks"
require_relative "../../app/domains/game/test/support/friendships"

# Two browsers, two friends who own no game of the pool: a season duel from the challenge to the result on both boards.
class SeasonDuelTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn
  include Decks
  include Friendships

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
    Presences.open(@lea, @hugo)
    make_friends(@lea, @hugo)
  end

  def as(player, &) = using_session({ @lea => "lea", @hugo => "hugo" }.fetch(player), &)

  def push_streams = perform_enqueued_jobs(only: [ PlayerStreamJob, DuelStreamJob ])

  def push_last_board_only(duel)
    clear_enqueued_jobs
    DuelStreamJob.perform_now(duel.id)
  end

  def open_duels(player)
    as(player) do
      resize_to(1400, 900)
      sign_in_browser(player.steam_id)
      visit duels_path(locale: :en)
      assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
    end
  end

  def challenge_with_conquest
    as(@lea) do
      click_on "Challenge a friend"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "challenge-friend-#{@hugo.token}"
        choose "challenge-deck-#{loadout_token("conquest")}"
        click_button "CHALLENGE"
      end
      assert_selector "#challenge-sent", text: /conquest/i
    end
    push_streams
  end

  def accept
    as(@hugo) do
      assert_selector "#challenge-received-dialog .duel-challenge__card", count: 15
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams
    as(@lea) { assert_selector "#duel-board" }
  end

  def play_first_turn(player)
    as(player) do
      visit current_path
      assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
      find(".arena-hand__card--playable", match: :first).click
      find(".arena-row--mine .arena-slot[data-open=true]").click
      assert_selector ".arena-row--mine .arena-slot--planned"
      find(".arena-console__end").click
      yield
    end
    push_streams
  end

  test "a duel with loadouts is challenged, accepted, played and won on both boards" do
    [ @lea, @hugo ].each { open_duels(it) }
    challenge_with_conquest
    accept

    duel = sole_season_duel
    draw_cheapest_first(duel)
    play_first_turn(@lea) { assert_no_selector ".arena-hand__card--playable" }
    play_first_turn(@hugo) { assert_selector "#duel-board[data-duel-arena-turn-value='1']", wait: 15 }
    as(@lea) { assert_selector "#duel-board[data-duel-arena-turn-value='1']", wait: 15 }

    play_season_duel_out(duel, challenger: @lea, opponent: @hugo)
    push_last_board_only(duel)
    [ @lea, @hugo ].each { |player| as(player) { assert_selector ".arena-result__verdict", wait: 30 } }
  end
end
