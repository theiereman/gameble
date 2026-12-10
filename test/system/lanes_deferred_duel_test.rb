require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/exact_viewport"
require_relative "../../app/domains/game/test/support/lanes_duels"

# Real browser journeys: the days per turn reach the challenge received, the Duels screen follows each turn, and a turn
# revealed while a player was away is played out to them once.
class LanesDeferredDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include ExactViewport
  include LanesDuels

  STAGING_WAIT = 20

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

  test "a placement moves the duel to waiting and empties the tab count until the friend has placed" do
    duel = duel_of(:lanes, deferred: true)

    using_session("lea") do
      sign_in_browser(@lea.steam_id)
      visit duels_path(locale: :fr)
      assert_selector "#duel-to-play-heading", text: "À VOUS DE JOUER · 1"
      assert_selector "#tab-duels-badge", text: "1", visible: :all

      place(@lea, duel)
      visit duels_path(locale: :fr)
      assert_selector "#duel-waiting-heading", text: "EN ATTENTE · 1"
      assert_no_selector "#duel-to-play-heading"
      assert_no_selector "#tab-duels-badge *", visible: :all

      place(@hugo, duel)
      visit duels_path(locale: :fr)
      assert_selector "#duel-to-play-heading", text: "À VOUS DE JOUER · 1"
      assert_selector "#tab-duels-badge", text: "1", visible: :all
    end
  end

  test "the first to place leaves, and watches the turn once on coming back, on a 360 by 640 phone" do
    duel = duel_of(:lanes, deferred: true)

    using_session("lea") do
      sign_in_browser(@lea.steam_id)
      viewport(360, 640)
      open_duel(duel)
      assert_selector ".lanes-deferred__strip", text: "DIFFÉRÉ"
      assert_selector ".lanes-deferred__left"
      assert_no_selector ".lanes-clock"
      assert_no_scroll

      place_by_taps
      assert_selector ".lanes-deferred__placed", text: "Cartes posées."
      assert_no_scroll
      click_on "RETOUR AUX DUELS"
      assert_selector "#duel-waiting-heading"
    end

    using_session("hugo") do
      sign_in_browser(@hugo.steam_id)
      viewport(360, 640)
      open_duel(duel)
      place_by_taps
      assert_turn 2
    end

    using_session("lea") do
      open_duel(duel)
      assert_selector "template[data-turn='1']", visible: :all
      assert_turn 2
      eventually("the turn should be marked as seen") { duel.seat_of(@lea).reload.seen_turn == 1 }

      open_duel(duel)
      assert_turn 2
      assert_no_selector "template[data-duel-lanes-target=replay]", visible: :all
    end
  end

  private

  def open_duel(duel) = visit(duel_path(token: duel.token, locale: :fr))

  def place_by_taps
    find(".lanes-player__hand .lanes-card__button", match: :first).click
    find(".lanes-board__target:not([aria-disabled])", match: :first).click
    assert_selector ".lanes-card--laid"
    click_button I18n.t("duels.lanes.player.reveal", locale: :fr)
  end

  def assert_turn(turn)
    assert_selector ".lanes-board__turn", text: "#{turn} / 4", wait: STAGING_WAIT
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
  end

  def place(player, duel)
    duel = duel.reload
    role = player == @lea ? :challenger : :opponent
    cards = [ { card: next_hand_card(duel.token, role), lane: 1 } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn: duel.awaited_turn, cards:).value!
  end
end
