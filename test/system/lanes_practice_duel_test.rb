require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# A practice lanes duel played in a real browser to its result, the bot answering each turn through its job.
class LanesPracticeDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels
  include ActiveJob::TestHelper

  STAGING_WAIT = 20

  setup do
    befriended_with_decks
    sign_in_browser(@lea.steam_id)
    resize_to(1440, 1400)
  end

  def answer_the_bot
    perform_the_bot
    perform_enqueued_jobs(only: DuelStreamJob)
  end

  def play_a_turn(turn)
    assert_selector ".lanes-board__turn", text: "Turn #{turn} / 4", wait: STAGING_WAIT
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
    answer_the_bot
    assert_selector ".lanes-board__ready", text: "READY"
    first(".lanes-player__hand .lanes-card__button").send_keys(:enter)
    page.driver.browser.switch_to.active_element.send_keys(:enter)
    click_button "REVEAL"
  end

  def focused = page.driver.browser.switch_to.active_element

  def focus_key = focused.attribute("data-focus-key").to_s

  def press(key) = focused.send_keys(key)

  def tab_to(prefix)
    40.times do
      return if focus_key.start_with?(prefix)

      press(:tab)
    end
    flunk "no tab stop starting with #{prefix}, the focus is on #{focused.tag_name} #{focus_key}"
  end

  def announcements = evaluate_script("window.announcements")

  def record_the_announcements
    execute_script(<<~JS)
      window.announcements = []
      const region = document.getElementById("lanes-announcement")
      new MutationObserver(() => window.announcements.push(region.textContent))
        .observe(region, { childList: true, characterData: true, subtree: true })
    JS
  end

  def assert_the_board_at_rest
    assert_selector "section[aria-label='Bot, 0 points']"
    assert_selector "section[aria-label='You, 0 points']"
    assert_selector "[role=toolbar][aria-label='Your hand']"
    assert_selector "[role=toolbar][aria-label='Lanes']", visible: :all, count: 1
    assert_no_selector "[role=toolbar][aria-label='Lanes']"
    %w[Left Centre Right].each do |place|
      assert_selector "[role=group][aria-label='#{place} lane: you 0, Bot 0 this turn']"
    end
    assert_equal %w[heading opponent toolbar lanes player journal], reading_order
    assert_equal 1, evaluate_script("document.querySelectorAll('.lanes-player__hand [tabindex=\\'0\\']').length")
  end

  def reading_order
    evaluate_script(<<~JS).sort_by(&:last).map(&:first)
      (() => {
        const all = Array.from(document.querySelectorAll("#duel-board *"))
        const parts = { heading: "h1", opponent: ".lanes-opponent", toolbar: ".lanes-board__targets", lanes: ".lanes-board__table",
          player: ".lanes-player", journal: "#duel-board > .lanes-journal" }
        return Object.entries(parts).map(([name, selector]) => [name, all.indexOf(document.querySelector(selector))])
      })()
    JS
  end

  def clipped_texts
    evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("#duel-board *"))
        .filter((element) => !element.closest(".visually-hidden, .card") && element.getClientRects().length > 0)
        .filter((element) => element.textContent.trim())
        .filter((element) => {
          const style = getComputedStyle(element)
          const cut = (overflow) => overflow === "hidden" || overflow === "clip"
          return (cut(style.overflowX) && element.scrollWidth > element.clientWidth + 1) ||
            (cut(style.overflowY) && element.scrollHeight > element.clientHeight + 1)
        })
        .map((element) => element.className)
    JS
  end

  def assert_nothing_clipped_at_double_text
    execute_script("document.documentElement.style.fontSize = '200%'")
    assert_empty clipped_texts
    execute_script("document.documentElement.style.fontSize = ''")
  end

  def place_one_card_by_keyboard(turn)
    tab_to("hand:")
    press(:enter)
    assert_equal "lane:1", focus_key
    assert_selector "[role=toolbar][aria-label='Lanes'] button[aria-label^='Place ']", count: 3
    assert_nothing_clipped_at_double_text if turn == 1
    page.document.synchronize { raise Capybara::ExpectationNotMet, "still animating" if evaluate_script("document.getAnimations().length").positive? }
    press(:enter)
    assert_match(/\Alaid:/, focus_key)
    assert_match(/played this turn, Enter to take it back\z/, focused.accessible_name)
  end

  def play_a_turn_by_keyboard(turn)
    assert_selector ".lanes-board__turn", text: "Turn #{turn} of 4", wait: STAGING_WAIT
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
    answer_the_bot
    assert_selector ".lanes-board__ready", text: "READY"
    assert_selector "section[aria-label^='Bot, '][aria-label$='has placed their cards']"
    place_one_card_by_keyboard(turn)
    tab_to("reveal")
    press(:enter)
  end

  def assert_focus_on_a_named_control
    assert_not_equal "body", focused.tag_name
    assert_not_empty focused.accessible_name
  end

  test "a practice duel is played with the keyboard alone and read as one sentence a turn" do
    visit duels_path(locale: :en)
    find_link("Practice against the bot").send_keys(:enter)
    find_button("Start practice").send_keys(:enter)
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
    execute_script("document.documentElement.dataset.motion = 'reduced'")
    assert_equal "duel-heading", focused.attribute("id")
    assert_the_board_at_rest
    assert_nothing_clipped_at_double_text
    record_the_announcements

    1.upto(4) do |turn|
      play_a_turn_by_keyboard(turn)
      if turn < 4
        assert_selector ".lanes-board__turn", text: "Turn #{turn + 1} of 4", wait: STAGING_WAIT
        assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
        assert_focus_on_a_named_control
        assert_match(/\Ahand:/, focus_key)
        assert_match(/\ATurn #{turn}: you .+, Bot .+; score \d+ to \d+(; .+ (is|are) out)?; turn #{turn + 1}, budget \d+\.\z/, announcements.last)
      end
    end

    assert_selector "#lanes-result-heading", wait: STAGING_WAIT
    assert_equal "lanes-result-heading", focused.attribute("id")
    assert_match(/\A(Win|Loss|Draw) .*Bot on points, \d+ to \d+/, find("#lanes-result-heading .visually-hidden").text(:all))
    assert_equal 4, announcements.size, announcements.inspect
    assert_match(/(Win against|Loss against|Draw with) Bot on points, \d+ to \d+\.\z/, announcements.last)
    assert_selector "section[aria-labelledby='lanes-result-heading'] ol[aria-labelledby='lanes-result-turns'] > li", count: 4
    assert_nothing_clipped_at_double_text
    page.document.synchronize { raise Capybara::ExpectationNotMet, "still animating" if evaluate_script("document.getAnimations().length").positive? }
  end

  test "a practice duel is played to its result and counts for nothing" do
    visit duels_path(locale: :en)
    click_on "Practice against the bot"
    click_on "Start practice"
    assert_selector "#duel-board h1", text: "Duel against Bot"
    assert_selector ".lanes-opponent__note", text: "Deck drawn from the catalog"
    assert_no_selector ".lanes-clock"
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all

    1.upto(4) { play_a_turn(it) }

    assert_selector "#lanes-result-heading", wait: STAGING_WAIT
    assert_selector ".lanes-result__note", text: "Practice: counts for nothing."
    assert_no_selector ".lanes-result .duel-capsule__link"
    assert_equal "finished", practice_duel_state
    assert_equal 0, duel_capsules_granted
    assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(@lea)
    assert_empty Game::RecentDuels.call(@lea)
  end

  test "leaving the board for another screen ends the practice duel, a reload does not" do
    visit duels_path(locale: :en)
    click_on "Practice against the bot"
    click_on "Start practice"
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all

    page.refresh
    assert_selector "#duel-board h1", text: "Duel against Bot"
    assert_equal "active", practice_duel_state

    execute_script("Turbo.visit(arguments[0])", duels_path(locale: :en))
    assert_selector "#duels-heading", visible: :all
    assert_link "Practice against the bot"
    assert_equal "finished", practice_duel_state
  end
end
