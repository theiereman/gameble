require "test_helper"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"

class DuelPlayerStreamTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
    @duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number, first: :challenger).value!
  end

  def notices_of(type) = PlayerStream.notices(Rails.configuration.event_store.read.of_type([ type ]).last)

  def duels_for(*players) = players.map { { player_id: it.id, topic: "duels" } }

  def shoot_first = shoot(@lea, @duel, card: 0, target: 0).value!

  test "a deferred shot pushes the duels topic to both players" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ duels_for(@lea, @hugo) ]) { shoot_first }
  end

  test "the deferred reminder pushes the duels topic to the shooter alone" do
    shoot_first
    travel 2.days - 1.hour

    assert_enqueued_with(job: PlayerStreamJob, args: [ duels_for(@hugo) ]) { Game::DuelReminderJob.perform_now(@duel.token, @duel.reload.move_number) }
  end

  test "a deadline missed, settled by the job, ends the duel for both and refreshes the winner's capsule counters" do
    shoot_first
    travel 3.days
    Game::SweepDuelDeadlinesJob.perform_now

    notices = notices_of(Game::DuelFinished)
    assert_equal [ @lea.id, @hugo.id ], notices.select { it[:kind] == "finished" }.map { it[:player_id] }
    assert_equal [ { player_id: @lea.id, topic: "bank", capsules: true } ], notices.select { it[:capsules] }
  end

  test "a live duel's shot and reminder tell no one" do
    @duel.update_columns(mode: "live", shot_days: nil)
    data = { duel_id: @duel.id, challenger_id: @lea.id, opponent_id: @hugo.id }

    PlayerStream::DUEL_TURN_EVENTS.each do |type|
      assert_includes PlayerStream::EVENTS, type
      assert_empty PlayerStream.notices(type.new(data:)), type.name
    end
  end

  test "a finish whose capsule was already won today refreshes no capsule counter" do
    shoot_first
    travel 3.days
    Game::SweepDuelDeadlinesJob.perform_now
    @duel.update_columns(capsule: Game::DuelCapsule::ALREADY_WON_TODAY)

    assert_empty notices_of(Game::DuelFinished).select { it[:capsules] }
  end

  test "a challenge lapsed by the job pushes the duels topic to both players" do
    travel 49.hours
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ [ @lea.id, "lapsed" ], [ @hugo.id, "lapsed" ] ], notices_of(Game::DuelChallengeLapsed).map { it.values_at(:player_id, :kind) }
  end
end
