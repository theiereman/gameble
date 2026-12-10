require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# What only a real browser can tell of the lanes board on a phone: whether it fits the screen, how large its targets are
# and how small its text is drawn.
class LanesPhoneDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels
  include ActiveJob::TestHelper

  STAGING_WAIT = 20
  SMALLEST_TEXT = 10
  SMALLEST_TARGET = 44
  TARGET_GAP = 8

  setup do
    befriended_with_decks
    sign_in_browser(@lea.steam_id)
  end

  # A window is larger than the page it shows, by a margin the browser settles on after the resize.
  def viewport(width, height)
    resize_to(width, height)
    eventually("the page should be #{width} by #{height}") do
      inner_width, inner_height = evaluate_script("[window.innerWidth, window.innerHeight]")
      next true if [ inner_width, inner_height ] == [ width, height ]

      window = page.driver.browser.manage.window.size
      resize_to(window.width + width - inner_width, window.height + height - inner_height)
      false
    end
  end

  def start_practice
    visit duels_path(locale: :fr)
    click_on I18n.t("duels.practice.button", locale: :fr)
    assert_selector "#duel-board"
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
  end

  def answer_the_bot
    perform_the_bot
    perform_enqueued_jobs(only: DuelStreamJob)
    assert_selector ".lanes-board__ready", text: I18n.t("duels.lanes.board.ready", locale: :fr)
  end

  def tap(selector) = find(selector, match: :first).click

  def assert_no_scroll
    assert_equal [ true, true ], evaluate_script(<<~JS)
      [document.documentElement.scrollHeight <= window.innerHeight, document.documentElement.scrollWidth <= window.innerWidth]
    JS
  end

  def small_texts
    evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("#duel-board *"))
        .filter((element) => !element.closest(".visually-hidden") && element.getClientRects().length > 0)
        .filter((element) => element.getBoundingClientRect().width > 1)
        .filter((element) => Array.from(element.childNodes).some((node) => node.nodeType === Node.TEXT_NODE && node.textContent.trim()))
        .filter((element) => parseFloat(getComputedStyle(element).fontSize) < #{SMALLEST_TEXT})
        .map((element) => `${element.className}: ${getComputedStyle(element).fontSize}`)
    JS
  end

  # Every pair of targets standing closer than the gap, and every target too small for a finger.
  def faulty_targets
    evaluate_script(<<~JS)
      (() => {
        const targets = Array.from(document.querySelectorAll("#duel-board button, #duel-board a"))
          .filter((element) => element.getClientRects().length > 0 && getComputedStyle(element).pointerEvents !== "none")
          .filter((element) => getComputedStyle(element).visibility !== "hidden")
          .map((element) => ({ name: element.className || element.tagName, box: element.getBoundingClientRect() }))
        const small = targets.filter(({ box }) => box.width < #{SMALLEST_TARGET} - 0.5 || box.height < #{SMALLEST_TARGET} - 0.5)
          .map(({ name, box }) => `${name} is ${box.width} x ${box.height}`)
        const close = targets.flatMap((one, index) => targets.slice(index + 1)
          .filter((other) => Math.max(other.box.left - one.box.right, one.box.left - other.box.right,
            other.box.top - one.box.bottom, one.box.top - other.box.bottom) < #{TARGET_GAP} - 0.5)
          .map((other) => `${one.name} stands against ${other.name}`))
        return small.concat(close)
      })()
    JS
  end

  def assert_fits
    assert_no_scroll
    assert_empty small_texts
    assert_empty faulty_targets
  end

  def wait_for_turn(turn)
    assert_selector ".lanes-board__turn", text: "#{turn} / 4", wait: STAGING_WAIT
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
  end

  def play_a_turn_by_two_taps(turn)
    wait_for_turn(turn)
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
    answer_the_bot
    assert_fits
    tap(".lanes-player__hand .lanes-card__button")
    assert_fits
    tap(".lanes-board__target:not([aria-disabled])")
    assert_selector ".lanes-card--laid"
    assert_fits
    click_button I18n.t("duels.lanes.player.reveal", locale: :fr)
    assert_selector ".lanes-journal__row", visible: :all, count: turn, wait: STAGING_WAIT
  end

  [ [ 360, 640 ], [ 430, 932 ] ].each do |width, height|
    test "a turn is played by two taps on a #{width} by #{height} phone without scrolling" do
      viewport(width, height)
      start_practice
      assert_no_selector ".top-bar"
      play_a_turn_by_two_taps(1)
      wait_for_turn(2)
      assert_fits
    end
  end

  test "a duel played to its result on a 360 by 640 phone fits at every turn, and the result takes the top bar back" do
    viewport(360, 640)
    start_practice

    1.upto(4) { play_a_turn_by_two_taps(it) }

    assert_selector "#lanes-result-heading", wait: STAGING_WAIT
    assert_selector ".top-bar"
    assert_no_selector ".lanes-board__journal"
  end

  test "the cards of a side are one target, and the journal and the draw pile open in a sheet" do
    viewport(360, 640)
    start_practice
    play_a_turn_by_two_taps(1)
    wait_for_turn(2)

    find(".lanes-lane__tap--mine", match: :first).click
    assert_selector "dialog[open] .lanes-details__title"
    find("dialog[open] .modal__close").click

    click_button I18n.t("duels.lanes.journal.title", locale: :fr)
    assert_selector "dialog[open] .lanes-journal__row", count: 1
    find("dialog[open] .modal__close").click

    find(".lanes-player__pile-open").click
    assert_selector "dialog[open] .lanes-player__drawn", minimum: 1
  end

  test "a card laid on the phone is taken back by a tap on its side" do
    viewport(360, 640)
    start_practice
    answer_the_bot
    tap(".lanes-player__hand .lanes-card__button")
    tap(".lanes-board__target")
    assert_selector ".lanes-card--laid", count: 1

    find(".lanes-lane__tap--mine", match: :first).click

    assert_no_selector ".lanes-card--laid"
  end

  test "the board stands in one column on a phone held sideways" do
    viewport(800, 360)
    start_practice

    assert_selector ".top-bar"
    tops = evaluate_script("Array.from(document.querySelectorAll('.lanes-opponent__cards > li'), (item) => item.getBoundingClientRect().top)")
    assert_equal 1, tops.uniq.size
    assert_operator evaluate_script("document.querySelector('.lanes-opponent').getBoundingClientRect().bottom"), :<=,
      evaluate_script("document.querySelector('.lanes-board__table').getBoundingClientRect().top")
    assert_operator evaluate_script("document.querySelector('.lanes-player').getBoundingClientRect().bottom"), :<=,
      evaluate_script("document.querySelector('.lanes-journal').getBoundingClientRect().top")
  end

  test "under 360 by 640 the board scrolls and nothing is cut" do
    viewport(320, 568)
    start_practice

    assert evaluate_script("document.documentElement.scrollHeight > window.innerHeight")
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")
    find(".lanes-player__reveal").execute_script("this.scrollIntoView({ block: 'end' })")
    assert_operator evaluate_script("document.querySelector('.lanes-player__reveal').getBoundingClientRect().bottom"), :<=, 568
    assert_empty small_texts
  end
end
