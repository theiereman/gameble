require "application_system_test_case"
require_relative "../support/exact_viewport"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/game_packs"
require_relative "../../app/domains/game/test/support/squad_wars"

class WarScreenTest < ApplicationSystemTestCase
  include ExactViewport
  include GamePacks
  include LiveDuels
  include SquadWars
  include SteamSignIn

  setup do
    build_war(starts_at: Time.current.utc.beginning_of_week)
    finish_war_duel(@ours.first, @theirs.first, at: Time.current - 1.hour)
    open_capsules!(@theirs.last, 3, on: @monday)
    @ours.first.update!(persona_name: "Ada")
    @theirs.first.update!(persona_name: "Bob")
    sign_in_browser(@ours.first.steam_id)
  end

  test "a running war shows both rosters side by side on a wide screen and the Pont's panel agrees" do
    visit home_path(locale: :en)
    panel_figures = all(".war-panel .war-front__score", visible: :all).map(&:text)
    click_on "See the war"

    assert_selector ".war__front", count: 3
    assert_selector ".war__switch", visible: :hidden
    assert_selector ".war__roster--ours table", visible: :visible
    assert_selector ".war__roster--theirs table", visible: :visible
    assert_equal panel_figures, all(".war__front-score").map(&:text)
    assert_text "FRONTS WON"
  end

  test "on a phone the rosters switch under a segmented, opponents first, and read at 320 px and at 200 % text" do
    viewport(320, 700)
    visit war_path(locale: :en)

    assert_selector ".war__switch"
    assert_selector ".war__roster--theirs .war-roster__list", text: "Bob"
    assert_no_selector ".war__roster--ours", visible: :visible
    find(".segmented__option", text: "YOUR SQUAD").click
    assert_selector ".war__roster--ours .war-roster__list", text: "Ada"
    assert_no_selector ".war__roster--theirs", visible: :visible
    assert_selector ".war__roster--ours .war-roster__line", text: "Duels 1 · Capsules 0 · Market 0"

    assert_no_horizontal_scroll
    execute_script("document.documentElement.style.fontSize = '200%'")
    assert_no_horizontal_scroll
    visit home_path(locale: :en)
    assert_selector ".war-panel"
    assert_no_horizontal_scroll
  ensure
    viewport(*SCREEN_SIZE)
  end

  test "DÉFIER on an opponent opens the sheet titled by their name and it reads at 320 px and at 200 % text" do
    deck_of(@ours.first, values: Array.new(8) { [ 5, 3 ] })
    viewport(320, 700)
    visit war_path(locale: :en)

    find(".war__roster--theirs .war-roster__list a[aria-label='Challenge Bob']").click

    assert_selector "#challenge-friend-sheet", visible: :all
    wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
    assert_selector "#challenge-friend-sheet .modal__title", text: "CHALLENGE BOB"
    assert_selector "#challenge-friend-sheet input[name=friend_token][checked]", visible: :all
    assert_sheet_fits
    execute_script("document.documentElement.style.fontSize = '200%'")
    assert_sheet_fits
  ensure
    viewport(*SCREEN_SIZE)
  end

  private

  def assert_sheet_fits
    eventually("the sheet should not scroll sideways") do
      evaluate_script("(() => { const body = document.querySelector('#challenge-friend-sheet .bottom-sheet__body'); return body.scrollWidth <= body.clientWidth })()")
    end
  end

  def assert_no_horizontal_scroll
    eventually("the page should not scroll sideways") { evaluate_script("document.documentElement.scrollWidth <= window.innerWidth") }
  end
end
