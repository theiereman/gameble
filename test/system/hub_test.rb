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

  test "the hub shows the Direction's screen with its envelope header, no title, and the menu still in the first screen" do
    sign_in

    assert_selector "#direction-communication[aria-label='Message from Management'] .direction-screen__from", text: /direction/i
    assert_selector "#direction-communication .direction-screen__time", text: /\d/
    assert_selector "#direction-communication .direction-screen__text", text: /\S/
    assert_no_selector "#direction-communication h2"
    assert_selector ".hub-menu .menu-item[aria-keyshortcuts='1']", visible: :visible
  end

  test "the personal window shows a personal message whose view is recorded, the same after a reload, and the daily message otherwise" do
    sign_in
    day = Time.current.utc.tomorrow.beginning_of_day

    travel_to(day + 12.hours + 30.minutes)
    visit home_path(locale: :fr)
    shown = find("#direction-communication .direction-screen__text").text
    assert_view_recorded

    visit home_path(locale: :fr)
    assert_selector "#direction-communication .direction-screen__text", text: shown
    assert_no_selector "#direction-communication.is-typing"
    assert_view_recorded

    travel_to(day + 30.minutes)
    visit home_path(locale: :fr)
    assert_selector "#direction-communication .direction-screen__text", text: /\S/
    assert_no_selector "#direction-communication .direction-screen__text", text: shown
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
    size = evaluate_script("parseFloat(getComputedStyle(document.querySelector('#direction-communication .direction-screen__text')).fontSize)")
    assert_operator size, :>=, 14
    assert_operator area["left"], :>=, 0
    assert_operator area["right"], :<=, viewport["width"]
    assert_operator area["height"], :<, 240
    assert_equal viewport["width"], evaluate_script("document.documentElement.scrollWidth")
  end

  def menu_top = box(".hub-menu")["top"]

  test "on a desktop the screen is the first block of the left column and the menu does not move while the text types" do
    resize_to(1400, 900)
    sign_in
    visit_in_daily_window

    area = box("#direction-communication")
    assert_area_readable
    assert_operator area["top"], :<=, box(".hub__title")["top"]
    assert_operator area["bottom"], :<=, menu_top
    assert_operator last_menu_item_bottom, :<=, viewport["height"]
    assert_below_stays_while_typing
  ensure
    travel_back
  end

  test "on a narrow desktop the screen stays above the menu, which does not move while the text types" do
    resize_to(900, 900)
    sign_in
    visit_in_daily_window

    assert_area_readable
    assert_operator box("#direction-communication")["bottom"], :<=, menu_top
    assert_below_stays_while_typing
  ensure
    travel_back
  end

  test "on a phone the screen comes first, above the heading, and the ticker keeps its markup" do
    resize_to(390, 844)
    sign_in
    visit_in_daily_window

    assert_area_readable
    assert_operator box("#direction-communication")["bottom"], :<=, box(".hub__title")["top"]
    assert_operator box("#direction-communication")["bottom"], :<=, viewport["height"]
    assert_selector "#live-ticker.ticker .ticker__inner[aria-hidden=true] .ticker__run", visible: :all
    assert_below_stays_while_typing(".hub__title")
  ensure
    travel_back
  end

  test "the screen keeps its height whatever the message, so a window change never moves the menu" do
    resize_to(1400, 900)
    sign_in
    first_height = box("#direction-communication")["height"]
    first_menu = menu_top

    evaluate_script("document.querySelector('#direction-communication .direction-screen__text').textContent = 'Short.'")
    assert_in_delta first_height, box("#direction-communication")["height"], 0.5
    assert_in_delta first_menu, menu_top, 0.5

    longest = I18n.t("communications.daily", locale: :en).values.max_by(&:length)
    evaluate_script("document.querySelector('#direction-communication .direction-screen__text').textContent = #{longest.to_json}")
    assert_in_delta first_height, box("#direction-communication")["height"], 0.5
    assert_in_delta first_menu, menu_top, 0.5
  end

  test "under reduced motion the screen shows the final state at once" do
    sign_in
    emulate_reduced_motion("reduce")
    visit home_path(locale: :en)

    assert_selector "#direction-communication .direction-screen__text", text: /\S/
    assert_no_selector "#direction-communication.is-typing"
    assert_equal "none", evaluate_script("getComputedStyle(document.querySelector('.direction-screen__bar')).animationName")
    assert_equal "none", evaluate_script("getComputedStyle(document.querySelector('.direction-screen__text')).maskImage")
  ensure
    emulate_reduced_motion("")
  end

  def emulate_reduced_motion(value)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: } ])
  end

  # A new screen value is what a window change brings: the text types itself again.
  # Outside the personal window no view is recorded, so no refresh puts the server's screen back mid-test.
  def visit_in_daily_window
    travel_to(Time.current.utc.tomorrow.beginning_of_day + 7.hours)
    visit home_path(locale: :en)
    assert_selector "#direction-communication .direction-screen__text", text: /\S/
  end

  def assert_below_stays_while_typing(below = ".hub-menu")
    execute_script(<<~JS)
      const screen = document.querySelector("#direction-communication")
      const menu = document.querySelector("#{below}")
      const until = performance.now() + 2200
      window.menuTops = []
      window.screenTyped = false
      const sample = () => {
        window.menuTops.push(menu.getBoundingClientRect().top)
        if (screen.classList.contains("is-typing")) window.screenTyped = true
        if (performance.now() < until) requestAnimationFrame(sample)
      }
      screen.dataset.directionScreenFreshValue = "true"
      screen.dataset.directionScreenScreenValue = "probe:" + Date.now()
      sample()
    JS
    sleep 2.4

    sampled = evaluate_script("({ tops: window.menuTops, typed: window.screenTyped })")
    assert sampled["typed"], "the text never typed"
    assert_operator sampled["tops"].size, :>, 10
    assert_in_delta sampled["tops"].min, sampled["tops"].max, 0.5
  end
end
