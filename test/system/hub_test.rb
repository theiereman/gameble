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

  test "the personal window shows a note whose view is recorded, the same after a reload" do
    sign_in
    travel_to(Time.current.utc.tomorrow.beginning_of_day + 12.hours + 30.minutes)
    visit home_path(locale: :fr)
    shown = find("#direction-communication .service-note__text").text
    assert_view_recorded

    visit home_path(locale: :fr)
    assert_selector "#direction-communication .service-note__text", text: shown
  ensure
    travel_back
  end

  def assert_view_recorded
    page.document.synchronize { raise Capybara::ExpectationNotMet, "no view recorded" unless Game::PersonalMessageHistory.call(@player, from: Time.current.utc.beginning_of_day, before: Time.current.utc.end_of_day).size == 1 }
  end

  def box(selector)
    evaluate_script(<<~JS)
      (() => {
        const rect = document.querySelector("#{selector}").getBoundingClientRect()
        return { top: rect.top, bottom: rect.bottom, left: rect.left, right: rect.right, height: rect.height }
      })()
    JS
  end

  test "the note sits under the showcase on both desktop widths, and folds down to its title" do
    sign_in

    [ 1400, 900 ].each do |width|
      resize_to(width, 900)
      visit home_path(locale: :en)
      assert_operator box("#direction-communication")["top"], :>=, box(".hub-showcase")["bottom"]
      assert_selector "#direction-communication .service-note__text", text: /\S/
    end

    open_height = box("#direction-communication")["height"]
    find("#direction-communication button").click
    assert_no_selector "#direction-communication .service-note__text", visible: :visible
    assert_operator box("#direction-communication")["height"], :<, open_height
  end

  test "a phone shows no note" do
    resize_to(390, 844)
    sign_in

    assert_selector "#direction-communication", visible: :hidden
    assert_no_selector "#direction-communication", visible: :visible
  end
end
