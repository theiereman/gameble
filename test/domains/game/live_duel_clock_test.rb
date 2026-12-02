require "test_helper"
require_relative "../../support/shooting_duels"
require_relative "../../support/live_duels"

# A live shot not played in 8 seconds is passed, the third pass loses, and a player who left is waited for 60 seconds.
class Game::LiveDuelClockTest < ActiveSupport::TestCase
  include ShootingDuels
  include LiveDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    shooting_deck(@lea)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
    @duel = start_practice(@lea)
    @duel.update!(mode: "live", move_deadline_at: 8.seconds.from_now, started_at: Time.current)
    @duel.seats.each { it.update!(mode: "live") }
    rig(@duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
    @duel.update!(move_deadline_at: 8.seconds.from_now)
    present(:challenger)
    present(:opponent)
  end

  def present(role, until_at = 1.hour.from_now) = seat_of(@duel, role).update!(present_until: until_at)

  def settle(move_number = @duel.reload.move_number) = Game::DuelDeadlineJob.perform_now(@duel.token, move_number)

  test "a shot not played in time is passed: the cards stay, the turn goes over and the clock restarts" do
    travel 11.seconds

    settle

    @duel.reload
    assert_equal [ "opponent", 1, true ], [ @duel.shooter, @duel.move_number, @duel.shots.last.passed ]
    assert_equal 8, (@duel.move_deadline_at - Time.current).round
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
      travel 11.seconds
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
    travel 8.seconds
    settle
    assert_equal [ "opponent", 1 ], [ @duel.reload.shooter, @duel.shots.count ]
  end

  test "the sweep catches a lost job" do
    travel 11.seconds
    assert_includes Game::DuelsDue.call(Time.current), @duel.token

    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal 1, @duel.reload.shots.count
  end
end
