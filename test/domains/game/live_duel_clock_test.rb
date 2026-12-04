require "test_helper"
require_relative "../../support/shooting_duels"
require_relative "../../support/live_duels"

# A live shot not played in 30 seconds is passed, the third pass loses, and a player who left is waited for 60 seconds.
class Game::LiveDuelClockTest < ActiveSupport::TestCase
  include ShootingDuels
  include LiveDuels
  include ActiveJob::TestHelper

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    shooting_deck(@lea)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
    @duel = start_practice(@lea)
    @duel.update!(mode: "live", move_deadline_at: 30.seconds.from_now, started_at: Time.current)
    @duel.seats.each { it.update!(mode: "live") }
    rig(@duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
    @duel.update!(move_deadline_at: 30.seconds.from_now)
    present(:challenger)
    present(:opponent)
  end

  def present(role, until_at = 1.hour.from_now) = seat_of(@duel, role).update!(present_until: until_at)

  def settle(move_number = @duel.reload.move_number) = Game::DuelDeadlineJob.perform_now(@duel.token, move_number)

  def beat(role) = Game::NoteDuelPresence.new.call(stream_key: seat_of(@duel, role).stream_key)

  def come_back(role, after: 20.seconds)
    travel after
    beat(role)
  end

  def seconds_on_the_clock = (@duel.reload.move_deadline_at - Time.current).round

  def presence_changes = Rails.configuration.event_store.read.of_type(Game::DuelPresenceChanged).count

  test "a shot not played in time is passed: the cards stay, the turn goes over and the clock restarts" do
    travel 33.seconds

    settle

    @duel.reload
    assert_equal [ "opponent", 1, true ], [ @duel.shooter, @duel.move_number, @duel.shots.last.passed ]
    assert_equal 30, (@duel.move_deadline_at - Time.current).round
    assert_equal 1, Game::DuelView.for(@duel, seat_of(@duel, :challenger)).mine.passes
  end

  test "a job that fires before the deadline, or after the shot was played, passes nothing" do
    shoot(@lea, @duel, card: 0, target: 0)
    move = @duel.reload.move_number
    travel 20.seconds
    settle(move - 1)
    @duel.update_columns(move_deadline_at: 5.seconds.from_now)
    settle

    assert_equal [ move, 1 ], [ @duel.reload.move_number, @duel.shots.count ]
  end

  test "the third passed turn loses by absence" do
    5.times do
      travel 33.seconds
      settle
    end

    @duel.reload
    assert_equal [ "finished", "absence", "opponent" ], [ @duel.state, @duel.ending, @duel.result ]
  end

  test "a player who left is not passed: the duel waits 60 seconds, then they lose" do
    present(:challenger, 1.second.from_now)
    travel 30.seconds
    settle
    assert_equal [ "active", 0 ], [ @duel.reload.state, @duel.shots.count ]
    assert_equal Time.current - 29.seconds + 60.seconds, Game::DuelView.for(@duel, seat_of(@duel, :opponent)).away_until

    travel 32.seconds
    settle

    @duel.reload
    assert_equal [ "finished", "absence", "opponent" ], [ @duel.state, @duel.ending, @duel.result ]
    assert_equal 0, @duel.shots.count
    assert_equal :absence, Game::DuelView.for(@duel, seat_of(@duel, :challenger)).ending
  end

  test "a player back within the 60 seconds gets a fresh shot clock" do
    present(:challenger, 1.second.from_now)
    travel 30.seconds
    Game::NoteDuelPresence.new.call(stream_key: seat_of(@duel, :challenger).stream_key)
    travel 3.seconds
    present(:challenger)
    settle

    assert_equal [ "active", 0 ], [ @duel.reload.state, @duel.shots.count ]
    travel 30.seconds
    settle
    assert_equal [ "opponent", 1 ], [ @duel.reload.shooter, @duel.shots.count ]
  end

  test "a reconnect loop gets one fresh clock, then resumes what was left until the turn is passed" do
    present(:challenger, 5.seconds.from_now)

    left = Array.new(16) do
      come_back(:challenger)
      seconds_on_the_clock
    end

    assert_equal 30.step(0, -2).to_a, left
    assert_equal 0, @duel.shots.count
    settle
    assert_equal [ "opponent", 1, true ], [ @duel.reload.shooter, @duel.shots.count, @duel.shots.last.passed ]
  end

  test "a second return resumes the time left when the player went away, the time spent connected deducted" do
    present(:challenger, 5.seconds.from_now)
    come_back(:challenger)
    travel 2.seconds
    beat(:challenger)

    come_back(:challenger)

    assert_equal 26, seconds_on_the_clock
    assert_enqueued_with(job: Game::DuelDeadlineJob, at: @duel.move_deadline_at + Game::DuelClock::JOB_DELAY)
  end

  test "a player who stays away after resuming is still waited 60 seconds, then loses" do
    present(:challenger, 5.seconds.from_now)
    2.times { come_back(:challenger) }

    travel 64.seconds
    settle
    assert_equal "active", @duel.reload.state
    travel 2.seconds
    settle

    assert_equal [ "finished", "absence", "opponent" ], [ @duel.reload.state, @duel.ending, @duel.result ]
  end

  test "the next turn gets its own single restart" do
    present(:challenger, 5.seconds.from_now)
    2.times { come_back(:challenger) }
    shoot(@lea, @duel, card: 0, target: 0)
    present(:opponent, 5.seconds.from_now)

    left = Array.new(2) do
      come_back(:opponent)
      seconds_on_the_clock
    end

    assert_equal [ 30, 28 ], left
  end

  test "the player who is not shooting leaves the clock alone" do
    present(:opponent, 5.seconds.from_now)

    assert_no_changes -> { @duel.reload.move_deadline_at } do
      come_back(:opponent, after: 6.seconds)
    end
    assert_nil @duel.clock_restarted_move
  end

  test "a departure noticed by the other seat and the return are each published once" do
    present(:challenger, 5.seconds.from_now)
    beat(:opponent)
    assert_equal 0, presence_changes

    travel 6.seconds
    2.times { beat(:opponent) }
    assert_equal 1, presence_changes

    2.times { beat(:challenger) }
    assert_equal 2, presence_changes
  end

  test "a deferred duel's clock and screens ignore presence" do
    @duel.update!(mode: "deferred", shot_days: 1, move_deadline_at: 1.day.from_now)
    @duel.seats.each { it.update!(mode: "deferred", present_until: nil) }

    assert_no_changes -> { @duel.reload.move_deadline_at } do
      beat(:challenger)
      come_back(:challenger)
    end
    assert_equal 0, presence_changes
  end

  test "the sweep catches a lost job" do
    travel 33.seconds
    assert_includes Game::DuelsDue.call(Time.current), @duel.token

    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal 1, @duel.reload.shots.count
  end
end
