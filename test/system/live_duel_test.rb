require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"

# Two browsers, two friends: one challenges from the Duels screen, the other answers in the dialog pushed over the
# screen they are on, and the accepted duel opens on both boards.
class LiveDuelTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn
  include LiveDuels

  PHONE = [ 390, 844 ].freeze

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
    deck_of(@lea, name: "Lea deck")
    deck_of(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
  end

  def sessions = { @lea => "lea", @hugo => "hugo" }

  def as(player, &)
    using_session(sessions.fetch(player)) do
      resize_to(*PHONE)
      block_given? ? yield : nil
    end
  end

  def open_duels_for(*players)
    players.each do |player|
      as(player) do
        sign_in_browser(player.steam_id)
        visit duels_path(locale: :en)
        assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
      end
    end
  end

  def push_streams = perform_enqueued_jobs(only: [ PlayerStreamJob, DuelStreamJob ])

  def challenge_hugo
    as(@lea) do
      click_on "Challenge a friend"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "challenge-friend-#{@hugo.token}"
        click_button "CHALLENGE"
      end
      assert_selector "#challenge-sent", text: "Waiting for Hugo"
      assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
    end
    push_streams
  end

  test "a challenge is sent, shown over the friend's screen with the cards by cost, accepted, and both land on the board" do
    open_duels_for(@lea, @hugo)
    challenge_hugo

    as(@hugo) do
      assert_selector "#challenge-received dialog[open] .duel-offer__title", text: /challenge received/i
      assert_selector ".duel-challenge__card", count: 8
      assert_no_text "Lea deck"
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams
    as(@lea) { assert_selector "#duel-board" }

    assert_equal "active", Game::Duel.sole.state

    as(@lea) do
      visit duels_path(locale: :en)
      assert_link "RESUME"
      resize_to(1400, 900)
      assert_link "RESUME"
    end
  end
end
