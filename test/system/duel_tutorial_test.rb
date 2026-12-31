require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_in_force"

# The duel tutorial over the Duels screen on a phone: only a browser has the dialog's focus and a video's loading.
class DuelTutorialTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesInForce

  test "a first visit to the duels opens the tutorial, which is walked through once and replayed from its button" do
    sign_in_browser(accounts_players(:player).steam_id)
    execute_script("localStorage.removeItem(#{DUEL_TUTORIAL_SEEN.to_json})")
    resize_to(360, 780)
    visit duels_path(locale: :en)

    assert_selector "#duel-tutorial[open] h3", text: /The cards/i
    assert_selector "#duel-tutorial video[src*='stats-en']"
    assert_selector "#duel-tutorial video[src]", count: 1, visible: :all
    assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")

    5.times { click_button "CONTINUE" }
    assert_selector "#duel-tutorial[open] h3", text: /Winning/i
    click_button "GOT IT"
    assert_no_selector "#duel-tutorial[open]"

    visit duels_path(locale: :en)
    assert_selector ".duel-tutorial__opener"
    assert_no_selector "#duel-tutorial[open]"

    click_link "HOW TO PLAY"
    assert_selector "#duel-tutorial[open] h3", text: /The cards/i
    send_keys(:escape)
    assert_no_selector "#duel-tutorial[open]"
    assert_equal "HOW TO PLAY", evaluate_script("document.activeElement.textContent").strip.upcase
  end
end
