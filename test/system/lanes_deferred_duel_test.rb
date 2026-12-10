require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# One journey in a real browser: the challenge sheet's days per turn reach the friend's challenge received.
class LanesDeferredDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels

  setup do
    befriended_with_decks
    go_offline(@hugo)
  end

  test "an offline friend is challenged with 2 days a turn and reads it on the challenge received" do
    using_session("lea") do
      sign_in_browser(@lea.steam_id)
      visit duels_path(locale: :fr)
      click_on "Défier un ami"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "DIFFÉRÉ", allow_label_click: true
        choose "challenge-friend-#{@hugo.token}", allow_label_click: true
        choose "2 jours", allow_label_click: true
        click_on "DÉFIER"
        assert_text "2 jours par tour"
      end
    end

    duel = deferred_duel_sent
    using_session("hugo") do
      sign_in_browser(@hugo.steam_id)
      visit duel_path(token: duel.token, locale: :fr)
      assert_selector ".duel-offer", text: "2 jours par tour"
    end
  end
end
