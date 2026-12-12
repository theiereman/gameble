require "test_helper"
require_relative "support/lanes_duels"
require "support/duels"
require "support/holdings"

class Game::SeeDuelTurnsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Duels
  include Holdings

  setup { befriended_with_decks }

  def revealed
    duel = rigged_lanes_duel(challenger: [ 1, 1 ], opponent: [ 1, 1 ])
    play_lanes_turn(duel, challenger: [ [ 0, 1 ] ])
    play_lanes_turn(duel, opponent: [ [ 0, 1 ] ])
    duel
  end

  def seen_turn(duel, role = "challenger") = Game::DuelSeat.find_by!(duel_id: duel.id, role:).seen_turn

  def see(duel, turn, player: @lea) = Game::SeeDuelTurns.new.call(player:, token: duel.token, turn:)

  test "a seat's watched turn only grows, up to the revealed turns, without a move or an event" do
    duel = revealed
    move_number = Game::Duel.find(duel.id).move_number

    assert_no_enqueued_jobs do
      assert_predicate see(duel, 1), :success?
      assert_equal 1, seen_turn(duel)
      see(duel, 4).value!
      assert_equal 2, seen_turn(duel)
      see(duel, 0).value!
      see(duel, -3).value!
      assert_equal 2, seen_turn(duel)
    end
    assert_equal [ 0, move_number ], [ seen_turn(duel, "opponent"), Game::Duel.find(duel.id).move_number ]
  end

  test "a player with no seat finds no duel" do
    duel = revealed

    assert_equal :duel_not_found, see(duel, 1, player: accounts_players(:administrator)).failure
  end

  test "a duel of another kind is superseded" do
    duel = duel_of(:shooting)

    assert_equal :superseded, see(duel, 1).failure
    assert_equal 0, seen_turn(duel)
  end
end
