require "test_helper"
require_relative "support/chromedriver_stale_nodes"
require_relative "support/chromedriver_storage_reset"
require_relative "support/system_diagnostics"

# CI's runner is slower than a development machine: a page re-rendered with
# sixty cards, or a redirect after a form, can take more than Capybara's
# default two seconds. The wait is a ceiling, never a delay.
Capybara.default_max_wait_time = 5

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include SystemDiagnostics

  # Each worker drives its own headless Chrome: more than two saturate a development machine.
  parallelize(workers: 2)

  # Headless Chrome. CHROME_BIN points at another Chrome-compatible browser, such as Chromium locally.
  # The browser window size. One browser serves every test of a worker, and
  # each named session keeps its own browser across tests, so a test that
  # resizes a window (a phone layout) is followed by one that finds the hub's
  # menu or the trade board laid out for a phone unless the size is
  # restored: the teardown below restores it in every session the test used.
  SCREEN_SIZE = [ 1400, 1400 ].freeze

  driven_by :selenium, using: :headless_chrome, screen_size: SCREEN_SIZE do |options|
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present?
    options.add_option("goog:loggingPrefs", { browser: "ALL" })
  end

  # The fixtures' cover and store hosts do not exist: the browser fails their
  # requests at once instead of waiting on name resolution, which a reveal
  # would otherwise wait out as long as the card's art.
  setup do
    browser = page.driver.browser
    browser.execute_cdp("Network.enable")
    browser.execute_cdp("Network.setBlockedURLs", urls: [ "*://*.example.test/*" ])
  end

  teardown do
    resize_to(*SCREEN_SIZE)
    @named_sessions.to_a.each { |name| using_session(name) { resize_to(*SCREEN_SIZE) } }
  end

  def using_session(name, &)
    (@named_sessions ||= Set.new) << name
    super
  end

  def resize_to(width, height)
    page.driver.browser.manage.window.resize_to(width, height)
  end

  def eventually(message, &condition)
    page.document.synchronize { raise Capybara::ExpectationNotMet, message unless condition.call }
  end

  # A dialog rises into place as it opens: a click during the rise can land
  # where its button no longer is.
  def wait_for_dialog_to_finish_opening(selector)
    eventually("#{selector} should be done opening") do
      evaluate_script("document.querySelector(#{selector.to_json})?.getAnimations({ subtree: true }).every((animation) => animation.playState !== 'running') ?? false")
    end
  end

  def choose_sort(label)
    eventually("the sort menu opens") do
      find(".sort summary").click unless page.has_css?(".sort[open]", wait: 0)
      page.has_css?(".sort[open] .sort__menu", wait: 0.5)
    end
    click_on label
  end

  # Each test starts without cookies. Capybara's reset clears them, then
  # waits for the requests still running, and every answer re-sends the
  # session cookie: a request the last page left in flight (the collection's
  # keepalive "seen" POST outlives the page) would sign the next test's
  # browser in. The cookies are cleared once more after that wait.
  def reset_browser_session
    Capybara.reset_sessions!
    page.driver.browser.execute_cdp("Network.clearBrowserCookies")
  end

  def after_teardown
    reset_browser_session
  ensure
    super
  end

  # Signing in and out through the shell's top bar: its sign-in link, then the
  # official Steam image on the sign-in screen, for a visitor; the player
  # menu's "Sign out" for a player.
  def click_steam_sign_in
    find(".top-bar .top-bar__end a[href*='/sign-in']").click
    find(".sign-in .steam-sign-in__button").click
  end

  def assert_signed_in
    assert_selector ".top-bar .player-chip", visible: :all
  end

  def sign_out
    find(".top-bar .player-chip__button").click
    within("#player-menu") { click_on "Sign out" }
  end

  def assert_signed_out
    assert_selector ".top-bar .top-bar__end a[href*='/sign-in']"
  end
end
