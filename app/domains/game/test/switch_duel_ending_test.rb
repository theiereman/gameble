require "test_helper"
require "support/trade_duel_scenario"

class Game::SwitchDuelEndingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include TradeDuelScenario

  def challenge_friend(days: nil) = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days:).value!

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.reload.move_number).value!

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
    assert_equal :not_open_version_two, end_duel(duel).failure
    assert_equal 1, events(Game::DuelSuperseded)
  end

  test "a challenge lapses" do
    assert_ended challenge_friend, "lapsed"
  end

  test "a live duel under way is cancelled" do
    duel = challenge_friend
    accept(duel)

    assert_ended duel, "cancelled"
  end

  test "a deferred duel under way is cancelled and its bell lines leave" do
    duel = challenge_friend(days: 2)
    accept(duel)
    Game::DuelNotice.create!(duel:, player_id: @hugo.id, kind: "your_shot", noticed_at: Time.current)

    assert_ended duel, "cancelled"
  end

  test "a practice duel is cancelled, whatever rules are in force" do
    duel = start_practice(@lea)
    release_shooting_rules

    assert_ended duel, "cancelled"
  ensure
    force_shooting_rules
  end

  test "a pending challenge from a trade leaves the trade open at its terms" do
    assert_ended challenge_from_trade.value!, "lapsed"

    assert_equal [ "open", nil ], [ @trade.reload.status, @trade.closed_at ]
  end

  test "a trade duel under way closes its trade cancelled and releases both stakes" do
    duel = challenge_from_trade.value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    assert_ended duel, "cancelled", held: [ 0, 0 ]

    assert_equal "cancelled", @trade.reload.status
    assert_not_nil @trade.closed_at
  end

  test "a duel of other rules and an unknown token are refused" do
    release_shooting_rules
    duel = challenge_friend

    assert_equal :not_open_version_two, end_duel(duel).failure
    assert_equal :not_open_version_two, Game::EndSupersededDuel.new.call(token: "nope").failure
    assert_equal "challenged", duel.reload.state
  ensure
    force_shooting_rules
  end

  def strand_trade
    duel = challenge_from_trade.value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    travel Game::DuelClock::DEFERRED_START + Game::DuelClock::JOB_DELAY
    Game::SweepDuelDeadlinesJob.perform_now
    assert_equal [ "lapsed", "duelled", nil ], [ duel.reload.state, @trade.reload.status, @trade.closed_at ]
  end

  test "a stranded trade closes cancelled, releasing nothing and noticing nobody" do
    strand_trade
    held = reserved
    notices = Game::DuelNotice.count
    close = -> { Game::CloseStrandedTrade.new.call(token: @trade.token) }

    assert_no_enqueued_jobs { assert_predicate close.call, :success? }

    assert_equal [ "cancelled", held, notices ], [ @trade.reload.status, reserved, Game::DuelNotice.count ]
    assert_not_nil @trade.closed_at
    assert_empty Game::TradeUpdates.call(@hugo)
    assert_equal :closed, Game::TradesOf.find(@lea, @trade.token).state
    assert_equal :trade_not_stranded, close.call.failure
    assert_equal [ 1, 0 ], [ events(Game::StrandedTradeClosed), events(Game::TradeCancelled) ]
  end

  test "a trade whose duel is still under way and an open trade are left alone" do
    assert_equal :trade_not_stranded, Game::CloseStrandedTrade.new.call(token: @trade.token).failure

    duel = challenge_from_trade.value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    assert_equal :trade_not_stranded, Game::CloseStrandedTrade.new.call(token: @trade.token).failure
    assert_equal "duelled", @trade.reload.status
  end
end
