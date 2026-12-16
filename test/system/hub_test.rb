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

  test "the personal window shows a personal message whose view is recorded, the same after a reload, and the daily message otherwise" do
    sign_in
    day = Time.current.utc.tomorrow.beginning_of_day

    travel_to(day + 12.hours + 30.minutes)
    visit home_path(locale: :fr)
    assert_selector "#direction-communication .direction-communication__kind", text: "Communication personnelle"
    shown = find("#direction-communication p").text
    assert_view_recorded

    visit home_path(locale: :fr)
    assert_selector "#direction-communication p", text: shown
    assert_view_recorded

    travel_to(day + 30.minutes)
    visit home_path(locale: :fr)
    assert_selector "#direction-communication p", text: /\S/
    assert_no_selector "#direction-communication .direction-communication__kind"
    assert_no_selector "#direction-communication p", text: shown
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

  def viewport
    evaluate_script("({ width: document.documentElement.clientWidth, height: window.innerHeight })")
  end

  def last_menu_item_bottom
    evaluate_script("Math.max(...[...document.querySelectorAll('.hub-menu .menu-item')].map((item) => item.getBoundingClientRect().bottom))")
  end

  def assert_area_readable
    area = box("#direction-communication")
    size = evaluate_script("parseFloat(getComputedStyle(document.querySelector('#direction-communication p')).fontSize)")
    assert_operator size, :>=, 14
    assert_operator area["left"], :>=, 0
    assert_operator area["right"], :<=, viewport["width"]
    assert_operator area["height"], :<, 200
    assert_equal viewport["width"], evaluate_script("document.documentElement.scrollWidth")
  end

  test "on a desktop the area sits beside the hub heading and the whole menu stays in the first screen" do
    resize_to(1400, 900)
    sign_in

    assert_area_readable
    assert_operator box("#direction-communication")["top"], :<, viewport["height"]
    assert_operator last_menu_item_bottom, :<=, viewport["height"]
  end

  test "on a narrow desktop the area sits under the menu without pushing it out of the first screen" do
    resize_to(900, 900)
    sign_in

    assert_area_readable
    assert_operator last_menu_item_bottom, :<=, viewport["height"]
    assert_operator box("#direction-communication")["top"], :>=, last_menu_item_bottom
  end

  test "on a phone the area follows the heading, inside the first screen, and the ticker keeps its markup" do
    resize_to(390, 844)
    sign_in

    assert_area_readable
    assert_operator box("#direction-communication")["top"], :>=, box(".hub__title")["bottom"]
    assert_operator box("#direction-communication")["bottom"], :<=, viewport["height"]
    assert_selector "#live-ticker.ticker .ticker__inner[aria-hidden=true] .ticker__run", visible: :all
  end
end
