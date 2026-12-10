require "application_system_test_case"
require_relative "../support/steam_sign_in"

class NativeAppSystemTest < ApplicationSystemTestCase
  include SteamSignIn

  PHONE = [ 390, 844 ].freeze
  APP = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 " \
    "Hotwire Native iOS; Turbo Native iOS; bridge-components: [haptics push-permission share top-bar]".freeze

  setup do
    player = accounts_players(:player)
    sign_in_browser(player.steam_id)
    resize_to(*PHONE)
    page.driver.browser.execute_cdp("Emulation.setUserAgentOverride", userAgent: APP)
    # The user agent override reaches the page, not the service worker, which would fetch the capsule screen as a browser.
    page.driver.browser.execute_cdp("Network.setBypassServiceWorker", bypass: true)
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.setUserAgentOverride", userAgent: "")
    page.driver.browser.execute_cdp("Network.setBypassServiceWorker", bypass: false)
  end

  test "a sheet's content scrolls down to the bottom edge of a screen with a home indicator" do
    page.driver.browser.execute_cdp("Emulation.setSafeAreaInsetsOverride", insets: { top: 47, bottom: 34, left: 0, right: 0 })
    visit library_cards_path(locale: :en)
    first("[data-bottom-sheet-opens]").click
    assert_selector ".bottom-sheet[open] .bottom-sheet__body"

    gap, room = page.evaluate_script(<<~JS)
      (async () => {
        const body = document.querySelector(".bottom-sheet[open] .bottom-sheet__body")
        await Promise.all(body.closest("dialog").getAnimations({ subtree: true }).map((animation) => animation.finished))
        return [window.innerHeight - body.getBoundingClientRect().bottom, parseFloat(getComputedStyle(body).paddingBottom)]
      })()
    JS
    assert_in_delta 0, gap, 1
    assert_operator room, :>=, 34
  ensure
    page.driver.browser.execute_cdp("Emulation.setSafeAreaInsetsOverride", insets: { top: 0, bottom: 0, left: 0, right: 0 })
  end

  test "in the app every screen keeps one header out of sight and no way back of its own, the capsule screen fits without a scroll, the collection's progress heads the page; an app that does not declare the native bar keeps the page's bar" do
    visit friends_path(locale: :en)

    assert_selector "html[data-native-app][data-native-bar]", visible: :all
    assert_no_selector ".tab-bar", visible: :all
    assert_selector "header.top-bar", count: 1, visible: :hidden
    assert_equal "0px", page.evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--tabbar-height').trim()")
    assert_equal "56px", page.evaluate_script("getComputedStyle(document.body).paddingTop")
    assert_equal [ 0, 0 ], page.evaluate_script("(() => { const box = document.querySelector('header.top-bar').getBoundingClientRect(); return [box.width, box.height] })()")

    visit booster_path(locale: :en)

    assert_selector ".booster[data-layout='phone']"
    room, content = page.evaluate_script("[window.innerHeight, document.documentElement.scrollHeight]")
    assert_operator content, :<=, room

    visit library_path(locale: :en)

    assert_selector ".native-status .collection-status"
    assert_no_selector ".top-bar__end .collection-status", visible: :all
    assert_operator page.evaluate_script("document.querySelector('.native-status .collection-status').getBoundingClientRect().top"), :>=, 56
    find(".native-status .collection-status").click
    assert_selector "#rarity-legend:popover-open"

    [ library_cards_path(locale: :en), friends_path(locale: :en), me_path(locale: :en), feed_path(locale: :en) ].each do |path|
      visit path

      assert_no_selector ".top-bar__previous, .top-bar__phone-back, .top-bar__start", visible: :all
    end

    page.driver.browser.execute_cdp("Emulation.setUserAgentOverride", userAgent: APP.sub(" top-bar", ""))
    visit friends_path(locale: :en)

    assert_selector "html[data-native-app]", visible: :all
    assert_no_selector "html[data-native-bar]", visible: :all
    assert_selector "header.top-bar .top-bar__end"
    assert_equal "0px", page.evaluate_script("getComputedStyle(document.body).paddingTop")
  end

  test "the page draws the avatar for the native bar, and a tap on the bar opens its panel right under it" do
    visit friends_path(locale: :en)
    connect_as_the_app

    report = top_bar_reports.last
    assert_match %r{\Adata:image/png;base64,}, report["avatar"]
    size = page.evaluate_script(<<~JS, report["avatar"])
      new Promise((resolve) => {
        const image = new Image()
        image.onload = () => resolve([image.naturalWidth, image.naturalHeight])
        image.src = arguments[0]
      })
    JS
    assert_equal [ 108, 108 ], size

    tap_on_the_bar "bell"

    assert_selector "#bell-panel:popover-open"
    top, right_gap = page.evaluate_script(<<~JS)
      (() => {
        const box = document.getElementById("bell-panel").getBoundingClientRect()
        return [box.top, window.innerWidth - box.right]
      })()
    JS
    assert_in_delta 56 + 8, top, 8
    assert_operator right_gap, :>=, 0

    tap_on_the_bar "menu"

    assert_selector "#player-menu:popover-open"
    assert_operator page.evaluate_script("document.getElementById('player-menu').getBoundingClientRect().top"), :>=, 56
  end

  test "a screen restored from the cache reports the server's counts, never the ones it was cached with" do
    visit library_cards_path(locale: :en)
    connect_as_the_app
    server_count = standard_count.to_s
    execute_script("document.querySelector('.bank-counter__item:not(.bank-counter__item--special) .bank-counter__count').textContent = '77'")
    eventually("the page should report the count it will be cached with") { top_bar_reports.last["standard"] == "77" }

    execute_script("Turbo.visit(#{trades_path(locale: :en).to_json})")
    assert_current_path trades_path(locale: :en)
    execute_script("window.sentToApp = []")
    page.go_back
    assert_current_path library_cards_path(locale: :en)

    eventually("the restored screen should report the server's count") { top_bar_reports.last&.fetch("standard") == server_count }
    assert_not_includes top_bar_reports.map { it["standard"] }, "77"
  end

  private
    # The controller reports as it connects, so a first report also says it now listens for the bar's taps.
    def connect_as_the_app
      execute_script(<<~JS)
        window.sentToApp = []
        window.HotwireNative.web.setAdapter({
          platform: "ios",
          supportedComponents: ["top-bar"],
          supportsComponent: () => true,
          receive: (message) => window.sentToApp.push(JSON.stringify(message))
        })
      JS
      eventually("the page should report the bar's state") { top_bar_reports.any? }
    end

    def tap_on_the_bar(panel)
      execute_script(<<~JS, panel)
        window.dispatchEvent(new CustomEvent("gameble:top-bar-panel", { detail: { panel: arguments[0] } }))
      JS
    end

    def top_bar_reports
      evaluate_script("window.sentToApp").map { JSON.parse(it) }.select { it["event"] == "state" }.map { it["data"] }
    end

    def standard_count
      evaluate_script("document.querySelector('.bank-counter__item .bank-counter__count').textContent").delete(",").to_i
    end
end
