require "test_helper"
require "support/trade_duel_scenario"

class Game::SwitchDuelEndingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include TradeDuelScenario

  def challenge_friend(days: nil) = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days:).value!

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.reload.move_number).value!

  def superseded(duel)
    Game::DuelRules.define_singleton_method(:current, @rules_in_force)
    duel.reload
  end

  def accept_from_trade = superseded(accept(challenge_from_trade.value!))

  def end_duel(duel) = Game::EndSupersededDuel.new.call(token: duel.token)

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  def reserved = [ @lea_holding, @hugo_holding ].map { it.reload.reserved }

  def assert_ended(duel, state, held: [ 0, 1 ])
    assert_no_enqueued_jobs { assert_predicate end_duel(duel), :success? }

    duel.reload
    assert_equal [ state, nil, nil ], [ duel.state, duel.result, duel.capsule ]
    assert_not_nil duel.ended_at
    assert_equal [ "left" ], Game::DuelSeat.where(duel_id: duel.id).distinct.pluck(:status)
    assert_empty Game::DuelNotice.where(duel_id: duel.id)
    assert_equal held, reserved
    assert_empty Game::DuelStake.reserved
    assert_equal :not_superseded, end_duel(duel).failure
    assert_equal 1, events(Game::DuelSuperseded)
  end

  test "a challenge lapses" do
    assert_ended superseded(challenge_friend), "lapsed"
  end

  test "a live duel under way is cancelled" do
    assert_ended superseded(accept(challenge_friend)), "cancelled"
  end

  test "a deferred duel under way is cancelled and its bell lines leave" do
    duel = superseded(accept(challenge_friend(days: 2)))
    assert_not_empty Game::DuelNotice.where(duel_id: duel.id)

    assert_ended duel, "cancelled"
  end

  test "a practice duel is cancelled" do
    assert_ended superseded(start_practice(@lea)), "cancelled"
  end

  test "a pending challenge from a trade leaves the trade open at its terms" do
    assert_ended superseded(challenge_from_trade.value!), "lapsed"

    assert_equal [ "open", nil ], [ @trade.reload.status, @trade.closed_at ]
  end

  test "a trade duel under way closes its trade cancelled and releases both stakes" do
    assert_ended accept_from_trade, "cancelled", held: [ 0, 0 ]

    assert_equal "cancelled", @trade.reload.status
    assert_not_nil @trade.closed_at
  end

  test "a duel of the current rules and an unknown token are refused" do
    duel = challenge_friend

    assert_equal :not_superseded, end_duel(duel).failure
    assert_equal :not_superseded, Game::EndSupersededDuel.new.call(token: "nope").failure
    assert_equal "challenged", duel.reload.state
  end
end
