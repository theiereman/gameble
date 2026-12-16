require "application_system_test_case"
require_relative "../support/steam_sign_in"

# The hub, "Pont de commandement": the item focused on the way back from the
# screen it opened.
class HubTest < ApplicationSystemTestCase
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
  end

  def focused_item
    page.evaluate_script("document.activeElement.getAttribute('aria-keyshortcuts')")
  end

  def sign_in
    sign_in_browser
    assert_current_path home_path(locale: :en)
  end

  def item(key)
    find(".hub-menu .menu-item[aria-keyshortcuts='#{key}']")
  end

  test "a number key in the menu opens its screen, and the item used is focused on the way back, once" do
    sign_in

    item("1").send_keys("2")
    assert_current_path library_path(locale: :en)
    find(".top-bar__home").click

    assert_selector ".hub-menu .menu-item[aria-keyshortcuts='2']:focus"

    visit home_path(locale: :en)
    assert_selector ".hub-menu"
    assert_nil focused_item
  end

  test "the hub shows the Direction's communiqué, with the menu still in the first screen" do
    sign_in

    assert_selector "#direction-communication h2", text: /message from management/i
    assert_selector "#direction-communication p", text: /\S/
    assert_selector ".hub-menu .menu-item[aria-keyshortcuts='1']", visible: :visible
  end
end
