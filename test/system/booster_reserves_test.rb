require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"

# Going back from the capsule screen after an opening shows the reserve left,
# not the one Turbo cached before.
class BoosterReservesTest < ApplicationSystemTestCase
  include GamePacks
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    sign_in_browser
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "" } ])
  end

  test "going back from the capsule screen shows the reserve left after opening, not the one cached before" do
    2.times { create_pack(@player, available_at: 3.hours.ago) }
    visit feed_path(locale: :en)
    assert_selector ".top-bar .packs-chip__count", text: "2"
    find(".top-bar a.packs-chip", match: :first).click
    find(".booster-canister").click
    assert_selector ".booster-card[data-dealt]", count: 5, wait: 10

    page.go_back

    assert_current_path feed_path(locale: :en)
    assert_selector ".top-bar .packs-chip__count", text: "1", wait: 0
  end
end
