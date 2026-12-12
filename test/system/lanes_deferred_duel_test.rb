require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/exact_viewport"
require_relative "../../app/domains/game/test/support/lanes_duels"

# A deferred duel on a small phone: it fits without scrolling, and a turn revealed while a player was away is played out
# to them once.
class LanesDeferredDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include ExactViewport
  include LanesDuels

  STAGING_WAIT = 20

  setup do
    befriended_with_decks
    go_offline(@hugo)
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
end
