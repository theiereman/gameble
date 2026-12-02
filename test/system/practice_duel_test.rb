require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/shooting_duels"

# A practice duel played to its end against the bot: on a phone by taps, on a desktop by the keyboard.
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
    assert_selector "#duel-board .duel-table__name", text: "Bot"
    assert_selector ".duel-table__note", text: "Deck drawn from the catalog"
    duel = rig(Game::Duel.practice.sole, challenger: Array.new(8) { STRONG }, opponent: Array.new(8) { WEAK })
    visit duel_path(token: duel.token, locale: :en)
    duel
  end

  def answer_the_bot
    perform_enqueued_jobs(only: [ Game::DuelBotJob, DuelStreamJob ])
    perform_enqueued_jobs(only: [ DuelStreamJob ])
  end

  def wait_for_my_shot_or_the_end
    eventually("my shot or the result") do
      page.has_css?("#duel-result", wait: 0) || page.has_css?("#duel-banner", text: "Your shot", wait: 0)
    end
  end

  def play_until_over(&shoot)
    8.times do
      break if page.has_css?("#duel-result", wait: 0)

      wait_for_my_shot_or_the_end
      break if page.has_css?("#duel-result", wait: 0)

      shoot.call
      eventually("the shot is written") { page.has_css?("#duel-result", wait: 0) || page.has_css?("#duel-banner", text: "Bot is aiming", wait: 0) }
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

  test "on a phone, taps aim and shoot: the card's details, AIM, a target, SHOOT AT, the bot answers, to the end" do
    resize_to(*PHONE)
    duel = start_and_rig

    play_until_over do
      first_hand = find(".duel-side--mine .duel-card[data-side=mine]", match: :first)
      first_hand.click
      wait_for_dialog_to_finish_opening("#duel-card-sheet")
      click_button "AIM"
      assert_selector "#duel-banner", text: "Aiming:"
      find(".duel-side--theirs .duel-card[data-front=true]", match: :first).click
      assert_selector "#duel-banner", text: /\d+% · Hit −\d+ · Miss −\d+/
      click_button(text: /SHOOT AT/)
    end

    assert_nothing_counted(duel)
    assert_operator duel.shots.where(shooter: "opponent").count, :>=, 1
  end

  test "on a desktop, the keyboard aims and shoots, and Escape leaves the aim" do
    duel = start_and_rig

    play_until_over do
      find(".duel-side--mine .duel-card[data-side=mine]", match: :first).send_keys(:enter)
      find("#duel-card-sheet button", text: "AIM").send_keys(:enter)
      assert_selector "#duel-banner", text: "Aiming:"
      page.send_keys(:escape)
      assert_selector ".duel-shoot[hidden]", visible: :all
      find(".duel-side--mine .duel-card[data-side=mine]", match: :first).send_keys(:enter)
      find("#duel-card-sheet button", text: "AIM").send_keys(:enter)
      find(".duel-side--theirs .duel-card[data-front=true]", match: :first).send_keys(:enter)
      find("button", text: /SHOOT AT/).send_keys(:enter)
    end

    assert_nothing_counted(duel)
  end
end
