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

  test "a practice duel is played to its result and counts for nothing" do
    visit duels_path(locale: :en)
    click_on "Practice against the bot"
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
end
