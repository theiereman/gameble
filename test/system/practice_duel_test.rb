require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/shooting_duels"

# A practice duel played to its end against the bot: on a phone by taps and drags, on a desktop by the keyboard.
class PracticeDuelTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn
  include ShootingDuels

  PHONE = [ 390, 844 ].freeze
  STRONG = [ 10, 5 ].freeze
  WEAK = [ 1, 1 ].freeze

  setup do
    @player = accounts_players(:player)
    shooting_deck(@player)
    sign_in_browser(@player.steam_id)
  end

  def start_and_rig
    visit duels_path(locale: :en)
    click_on "Practice against the bot"
    assert_selector "#duel-board .duel-table__name", text: /bot/i
    assert_selector ".duel-table__note", text: "Deck drawn from the catalog"
    duel = rig(Game::Duel.practice.sole, challenger: Array.new(8) { STRONG }, opponent: Array.new(8) { WEAK })
    visit duel_path(token: duel.token, locale: :en)
    duel
  end

  def hand_card = find(".duel-side--mine .duel-card[data-side=mine]", match: :first)

  def front_target = find(".duel-side--theirs .duel-card[data-front=true]", match: :first)

  def pointer = page.driver.browser.action

  def resize_to_viewport(width, height)
    resize_to(width, height)
    resize_to(width, 2 * height - evaluate_script("window.innerHeight"))
  end

  def answer_the_bot
    perform_enqueued_jobs(only: [ Game::DuelBotJob, DuelStreamJob ])
    perform_enqueued_jobs(only: [ DuelStreamJob ])
  end

  def wait_for_my_shot_or_the_end
    eventually("my shot or the result") do
      page.has_css?("#duel-result", wait: 0) || page.has_css?("#duel-banner", text: /Your shot/i, wait: 0)
    end
  end

  def play_until_over(&shoot)
    8.times do
      break if page.has_css?("#duel-result", wait: 0)

      wait_for_my_shot_or_the_end
      break if page.has_css?("#duel-result", wait: 0)

      shoot.call
      eventually("the shot is written") { page.has_css?("#duel-result", wait: 0) || page.has_css?("#duel-banner", text: /Bot is aiming/i, wait: 0) }
      answer_the_bot
    end
    assert_selector "#duel-result", wait: 10
  end

  def assert_nothing_counted(duel)
    assert_selector "#duel-result", text: "Practice: counts for nothing."
    assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(@player)
    assert_empty Game::RecentDuels.call(@player)
    assert_equal "finished", duel.reload.state
  end

  test "on a phone, a tap picks the shooter and a tap on a target fires at once, the bot answers, to the end" do
    resize_to(*PHONE)
    duel = start_and_rig

    play_until_over do
      hand_card.click
      assert_selector "#duel-banner", text: "Aiming:"
      assert_no_button "SHOOT"
      front_target.click
    end

    assert_nothing_counted(duel)
    assert_operator duel.shots.where(shooter: "opponent").count, :>=, 1
    assert_no_selector ".duel-thread .card__line"
    assert_operator evaluate_script("document.querySelector('.duel-thread').getBoundingClientRect().top"), :>,
      evaluate_script("document.querySelector('.duel-tally').getBoundingClientRect().bottom")
    find(".duel-thread__head").click
    assert_no_selector ".duel-thread__shot"
  end

  test "on a phone, the board fits the screen with its own header and no top bar" do
    resize_to_viewport(*PHONE)
    start_and_rig
    wait_for_my_shot_or_the_end

    assert_no_selector ".top-bar"
    assert_selector ".duel-table__back"
    assert_no_selector ".duel-journal"
    eventually("the board fits without scrolling") do
      page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth && document.documentElement.scrollHeight <= window.innerHeight")
    end
  end

  test "on a phone, dragging a hand card onto a target previews the shot at the top and releasing shoots" do
    resize_to(*PHONE)
    duel = start_and_rig
    wait_for_my_shot_or_the_end

    pointer.click_and_hold(hand_card.native).move_to(front_target.native).perform
    assert_selector ".duel-aim:not([hidden]) .duel-aim__reticle"
    assert_selector ".duel-card[data-locked]"
    assert_selector ".duel-preview .duel-preview__chance", text: /\d+%/
    assert_selector ".duel-preview__outcome[data-owner=theirs]", text: /Hit\s+Bot\s+\d+ → \d+/i
    assert_selector ".duel-preview__outcome[data-owner=mine]", text: /Miss\s+You\s+\d+ → \d+/i
    assert_no_selector ".duel-card__figure"
    pointer.release.perform

    eventually("the shot is written") { duel.reload.shots.count == 1 }
  end

  test "a drag released off any target, or a shooter tapped twice, shoots nothing" do
    resize_to(*PHONE)
    duel = start_and_rig
    wait_for_my_shot_or_the_end

    pointer.click_and_hold(hand_card.native).move_to(find("#duel-banner").native).perform
    assert_selector ".duel-aim:not([hidden]) .duel-aim__reticle"
    assert_no_selector ".duel-card[data-locked]"
    pointer.release.perform
    assert_selector ".duel-aim[hidden]", visible: :all
    assert_selector "#duel-banner", text: /Your shot/i

    front_target.click
    hand_card.click
    assert_selector ".duel-card[data-shooter]"
    hand_card.click
    assert_no_selector ".duel-card[data-shooter]"
    assert_equal 0, duel.reload.shots.count
  end

  test "Escape in the middle of a drag leaves the aim and shoots nothing" do
    resize_to(*PHONE)
    duel = start_and_rig
    wait_for_my_shot_or_the_end

    pointer.click_and_hold(hand_card.native).move_to(front_target.native).perform
    assert_selector ".duel-card[data-locked]"
    page.send_keys(:escape)
    pointer.release.perform
    assert_selector ".duel-aim[hidden]", visible: :all
    assert_no_selector ".duel-preview"
    assert_equal 0, duel.reload.shots.count
  end

  test "on a desktop, the keyboard aims and shoots, and Escape leaves the aim" do
    duel = start_and_rig

    play_until_over do
      hand_card.send_keys(:enter)
      assert_selector "#duel-banner", text: "Aiming:"
      page.send_keys(:escape)
      assert_no_button "CANCEL"
      hand_card.send_keys(:enter)
      front_target.send_keys(:enter)
      find("button", text: /SHOOT AT/).send_keys(:enter)
    end

    assert_nothing_counted(duel)
  end
end
