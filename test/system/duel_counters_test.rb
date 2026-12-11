require "application_system_test_case"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/steam_sign_in"

class DuelCountersTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include SteamSignIn

  setup do
    befriended_with_decks
    @duel = duel_of(:lanes, deferred: true)
    Game::ReceiveSeasonAllocation.new.call(player: @lea, season: Catalog::PublishedSeason.call).value!
    clear_enqueued_jobs
  end

  def push = perform_enqueued_jobs(only: PlayerStreamJob)

  def special_capsules = Game::BankSummary.reserve(@lea).fetch(:special)

  def place_a_card
    cards = [ { card: next_hand_card(@duel.token), lane: 1 } ]
    Game::PlaceCards.new.call(player: @lea, token: @duel.token, turn: @duel.reload.awaited_turn, cards:).value!
  end

  def miss_the_deadline
    @duel.reload.update_columns(move_deadline_at: 1.minute.ago)
    sweep_duel_deadlines
  end

  test "a deferred placement and a missed deadline move the Duels badge, the bell and the capsule counter without a reload" do
    sign_in_browser(@lea.steam_id)
    visit home_path(locale: :en)
    assert_selector "turbo-cable-stream-source[channel=PlayerStreamChannel][connected]", visible: :all
    assert_selector "#tab-duels-badge .tab-bar__badge", text: "1", visible: :all
    before = special_capsules
    assert_selector "#special-chip .packs-chip__special-count", text: before.to_s, visible: :all
    page.execute_script("window.neverReloaded = true")

    place_a_card
    push
    assert_no_selector "#tab-duels-badge .tab-bar__badge", visible: :all

    miss_the_deadline
    place_a_card
    miss_the_deadline
    push
    assert_equal before + 1, special_capsules
    assert_selector "#special-chip .packs-chip__special-count", text: (before + 1).to_s, visible: :all
    find(".bell__button").click
    assert_selector "#bell-panel .bell__sentence", text: /victory/
    assert page.evaluate_script("window.neverReloaded")
  end
end
