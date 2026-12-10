require "application_system_test_case"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"
require_relative "../support/steam_sign_in"

class DuelCountersTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include SteamSignIn

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
    @duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number, first: :challenger).value!
    Game::ReceiveSeasonAllocation.new.call(player: @lea, season: Catalog::PublishedSeason.call).value!
    clear_enqueued_jobs
  end

  def push = perform_enqueued_jobs(only: PlayerStreamJob)

  def special_capsules = Game::BankSummary.reserve(@lea).fetch(:special)

  test "a deferred shot and a missed deadline move the Duels badge, the bell and the capsule counter without a reload" do
    sign_in_browser(@lea.steam_id)
    visit home_path(locale: :en)
    assert_selector "turbo-cable-stream-source[channel=PlayerStreamChannel][connected]", visible: :all
    assert_selector "#tab-duels-badge .tab-bar__badge", text: "1", visible: :all
    before = special_capsules
    assert_selector "#special-chip .packs-chip__special-count", text: before.to_s, visible: :all
    page.execute_script("window.neverReloaded = true")

    shoot(@lea, @duel, card: 0, target: 0).value!
    push
    assert_no_selector "#tab-duels-badge .tab-bar__badge", visible: :all

    @duel.reload.update_columns(move_deadline_at: 1.minute.ago)
    Game::SweepDuelDeadlinesJob.perform_now
    push
    assert_equal before + 1, special_capsules
    assert_selector "#special-chip .packs-chip__special-count", text: (before + 1).to_s, visible: :all
    find(".bell__button").click
    assert_selector "#bell-panel .bell__sentence", text: /victory/
    assert page.evaluate_script("window.neverReloaded")
  end
end
