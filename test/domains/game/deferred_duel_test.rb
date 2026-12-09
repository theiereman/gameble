require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"

# A deferred challenge to an offline friend: a shot a day to the end, a lapse at 48 hours, a loss on a missed deadline.
class Game::DeferredDuelTest < ActiveSupport::TestCase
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
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def challenge(days = 2) = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days:)

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number, first: :challenger).value!

  def sweep = Game::SweepDuelDeadlinesJob.perform_now

  test "an offline friend is challenged for days per shot, beside a live duel, and the shots move the deadline" do
    duel = challenge.value!
    assert_equal [ "deferred", 2, 48.hours.from_now ], [ duel.mode, duel.shot_days, duel.move_deadline_at ]
    assert Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 1).success?

    active = accept(duel)
    assert_equal [ "active", 48.hours.from_now ], [ active.state, active.move_deadline_at ]

    shoot(@lea, active, card: 0, target: 0)
    assert_equal 2.days.from_now, active.reload.move_deadline_at
  end

  test "days outside one to three are refused" do
    assert_equal :invalid_days, challenge(4).failure
  end

  test "a challenge not accepted within 48 hours lapses with no result" do
    duel = challenge.value!
    travel 49.hours
    sweep

    assert_equal [ "lapsed", nil ], [ duel.reload.state, duel.result ]
  end

  test "an accepted duel whose first shot is not played within 48 hours lapses" do
    duel = accept(challenge.value!)
    travel 49.hours
    sweep

    assert_equal [ "lapsed", nil ], [ duel.reload.state, duel.result ]
  end

  test "a missed shot deadline loses the duel" do
    duel = accept(challenge.value!)
    shooter = duel.shooter == "challenger" ? @lea : @hugo
    shoot(shooter, duel, card: 0, target: 0)
    travel 3.days
    sweep

    duel.reload
    assert_equal [ "finished", "absence", shooter == @lea ? "challenger" : "opponent" ], [ duel.state, duel.ending, duel.result ]
  end
end
