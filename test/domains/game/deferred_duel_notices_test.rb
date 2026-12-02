require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"

# A deferred duel holds one bell line per player that follows the duel's state, and a refusal tells the challenger nothing.
class Game::DeferredDuelNoticesTest < ActiveSupport::TestCase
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
    @duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
  end

  def lines(player) = Game::BellItems.call(player).duels

  def accept(first: :challenger) = Game::AcceptChallenge.new.call(player: @hugo, token: @duel.token, move_number: @duel.reload.move_number, first:).value!

  test "the challenge is one line for the friend and none for the challenger" do
    assert_equal [ :received, @lea.id ], lines(@hugo).sole.then { [ it.kind, it.opponent.id ] }
    assert_empty lines(@lea)
  end

  test "a refusal removes the line and tells the challenger nothing" do
    Game::RefuseChallenge.new.call(player: @hugo, token: @duel.token, move_number: @duel.move_number).value!

    assert_empty lines(@hugo)
    assert_empty lines(@lea)
  end

  test "the line follows the shots: the one who must shoot is told" do
    accept

    assert_equal [ :your_shot ], lines(@lea).map(&:kind)
    assert_empty lines(@hugo)

    shoot(@lea, @duel, card: 0, target: 0)

    assert_equal [ :your_shot ], lines(@hugo).map(&:kind)
    assert_empty lines(@lea)
  end

  test "a staked acceptance tells the challenger to launch" do
    Game::DuelNotice.where(duel_id: @duel.id).delete_all
    @duel.update!(state: "accepted")
    Game::DuelNotice.follow(@duel, @duel.seats.index_by { it.role.to_sym })

    assert_equal [ :to_launch ], lines(@lea).map(&:kind)
    assert_empty lines(@hugo)
  end

  test "a lapsed challenge tells its sender, and a read line is hidden through its key" do
    travel 49.hours
    Game::SweepDuelDeadlinesJob.perform_now

    line = lines(@lea).sole
    assert_equal :lapsed, line.kind
    assert_empty lines(@hugo)
    assert_includes Game::MarkBellRead.new.call(player: @lea, keys: [ "duel-notice:#{line.token}:lapsed:#{line.noticed_at.utc.iso8601(6)}" ]).value!, "duel-notice:#{line.token}:lapsed:#{line.noticed_at.utc.iso8601(6)}"
  end

  test "a duel lost by the deadline is a finished line for both" do
    accept
    shoot(@lea, @duel, card: 0, target: 0)
    travel 3.days
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ [ :finished, :win ], [ :finished, :loss ] ], [ lines(@lea), lines(@hugo) ].map { [ it.sole.kind, it.sole.outcome ] }
  end
end
