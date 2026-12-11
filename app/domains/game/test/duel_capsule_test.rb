require "test_helper"
require_relative "support/lanes_duels"

# The first win of the UTC day gives a duel capsule, granted by the operation that finishes the duel.
class Game::DuelCapsuleTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels

  setup do
    befriended_with_decks
  end

  # A live duel past its deadline with the challenger gone, so its absence wins the opponent the duel.
  def live_duel
    duel = duel_of(:lanes)
    duel.update_columns(move_deadline_at: 5.minutes.ago, started_at: 5.minutes.ago)
    seat_of(duel, :challenger).update!(present_until: 5.minutes.ago)
    seat_of(duel, :opponent).update!(present_until: 1.minute.from_now)
    duel
  end

  def forfeit(duel) = Game::ForfeitByAbsence.new.call(token: duel.token, turn: duel.awaited_turn)

  def duel_packs(player) = Game::Pack.where(player_id: player.id, kind: "duel")

  def award(duel, ending)
    ended = Game::DuelTurnSteps::Ending.new(ending:, winner: :opponent)
    Game::DuelCapsule.award(duel, duel.seats.index_by { it.role.to_sym }, ended, Time.current)
  end

  test "a win by the opponent's absence gives the winner a capsule of three cards and records it" do
    duel = live_duel

    assert_predicate forfeit(duel), :success?

    assert_equal [ "absence", "opponent", "granted" ], duel.reload.values_at(:ending, :result, :capsule)
    assert_equal 3, duel_packs(@hugo).sole.card_season_ids.size
    assert_empty duel_packs(@lea)
  end

  test "a second win the same UTC day gives no second capsule" do
    forfeit(live_duel)
    second = live_duel

    assert_predicate forfeit(second), :success?

    assert_equal "already_won_today", second.reload.capsule
    assert_equal 1, duel_packs(@hugo).count
  end

  test "a win over a removed player and a practice duel give none" do
    duel = live_duel

    assert_nil award(duel, :removed)
    assert_equal "granted", award(duel, :absence)
    assert_nil award(duel.tap { it.update!(mode: "practice") }, :absence)
  end
end
