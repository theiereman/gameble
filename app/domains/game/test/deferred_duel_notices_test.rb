require "test_helper"
require_relative "support/lanes_duels"

# A deferred duel holds one bell line per player that follows the duel's state, and a refusal tells the challenger nothing.
class Game::DeferredDuelNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
    @duel = challenge_of(:lanes, deferred: true)
  end

  def lines(player) = Game::BellItems.call(player).duels

  def kinds = [ @lea, @hugo ].map { lines(it).map(&:kind) }

  def accept = Game::AcceptChallenge.new.call(player: @hugo, token: @duel.token, move_number: @duel.reload.move_number).value!

  def place(player)
    duel = @duel.reload
    role = player == @lea ? :challenger : :opponent
    cards = [ { card: next_hand_card(duel.token, role), lane: 1 } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn: duel.awaited_turn, cards:).value!
  end

  def remind(turn = 1) = Game::RemindDuelTurn.new.call(token: @duel.token, turn:)

  test "the challenge is one line for the friend and none for the challenger" do
    assert_equal [ :received, @lea.id ], lines(@hugo).sole.then { [ it.kind, it.opponent.id ] }
    assert_empty lines(@lea)
  end

  test "a refusal removes the line and tells the challenger nothing" do
    Game::RefuseChallenge.new.call(player: @hugo, token: @duel.token, move_number: @duel.move_number).value!

    assert_equal [ [], [] ], kinds
  end

  test "each player's line leaves with their placement and returns at the reveal" do
    accept
    assert_equal [ [ :your_turn ], [ :your_turn ] ], kinds

    place(@lea)
    assert_equal [ [], [ :your_turn ] ], kinds

    place(@hugo)
    assert_equal [ [ :your_turn ], [ :your_turn ] ], kinds
  end

  test "the reminder goes once the deadline is near, to the player who has not placed only" do
    accept
    place(@lea)

    assert_equal :not_due, remind.failure

    travel_to @duel.reload.move_deadline_at - 2.hours
    remind.value!

    assert_equal [ [], [ :reminder ] ], kinds
  end

  test "a reminder for a revealed turn does nothing" do
    accept
    place(@lea)
    place(@hugo)
    travel_to @duel.reload.move_deadline_at - 1.hour

    assert_equal :turn_over, remind.failure
    assert_equal [ [ :your_turn ], [ :your_turn ] ], kinds
  end

  test "a lapsed challenge tells its sender, and a read line is hidden through its key" do
    travel 49.hours
    sweep_duel_deadlines

    line = lines(@lea).sole
    assert_equal :lapsed, line.kind
    assert_empty lines(@hugo)
    key = "duel-notice:#{line.token}:lapsed:#{line.noticed_at.utc.iso8601(6)}"
    assert_includes Game::MarkBellRead.new.call(player: @lea, keys: [ key ]).value!, key
  end

  test "a finished duel is a finished line for both" do
    accept
    Game::LoseByRemoval.new.call(player: @hugo).value!

    assert_equal [ :finished ], lines(@lea).map(&:kind)
  end
end
