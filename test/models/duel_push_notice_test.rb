require "test_helper"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"

class DuelPushNoticeTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend(@lea, @hugo)
    @hugo.update_columns(reachable_until: nil)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.reload.move_number, first: :challenger).value!

  def pushed = enqueued_jobs.select { it[:job] == PushNoticeJob }.flat_map { it[:args].first }.map { it.symbolize_keys.slice(:player_id, :kind) }

  test "the challenge, the acceptance and each shot are pushed to who must act, after commit" do
    duel = challenge
    assert_equal [ { player_id: @hugo.id, kind: "duel_received" } ], pushed

    clear_enqueued_jobs
    accept(duel)
    assert_includes pushed, { player_id: @lea.id, kind: "duel_accepted" }

    clear_enqueued_jobs
    shoot(@lea, duel, card: 0, target: 0)
    assert_equal [ { player_id: @hugo.id, kind: "duel_your_shot" } ], pushed
  end

  test "a refusal tells the challenger nothing" do
    duel = challenge
    clear_enqueued_jobs
    Game::RefuseChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    assert_empty pushed
  end

  test "a lapsed challenge is pushed to its sender" do
    challenge
    clear_enqueued_jobs
    travel 49.hours
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ { player_id: @lea.id, kind: "duel_lapsed" } ], pushed
  end

  test "the reminder is queued 2 hours before the shot deadline, notes the bell once and pushes the shooter" do
    duel = challenge
    accept(duel)
    reminder = enqueued_jobs.find { it[:job] == Game::DuelReminderJob }
    assert_in_delta (duel.reload.move_deadline_at - 2.hours).to_f, reminder[:at], 1

    clear_enqueued_jobs
    Game::DuelReminderJob.perform_now(duel.token, duel.move_number)

    assert_equal [ { player_id: @lea.id, kind: "duel_reminder" } ], pushed
    assert_equal [ :reminder ], Game::BellItems.call(@lea).duels.map(&:kind)
  end

  test "a reminder for a shot already played does nothing" do
    duel = challenge
    accept(duel)
    stale = duel.reload.move_number
    shoot(@lea, duel, card: 0, target: 0)
    clear_enqueued_jobs
    Game::DuelReminderJob.perform_now(duel.token, stale)

    assert_empty pushed
    assert_equal [ :your_shot ], Game::BellItems.call(@hugo).duels.map(&:kind)
  end

  test "a live duel pushes nothing" do
    @hugo.update_columns(reachable_until: 1.hour.from_now)
    Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token)

    assert_empty pushed
  end
end
