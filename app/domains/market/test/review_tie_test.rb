require "test_helper"
require "support/alt_signal_seeds"
require_relative "support/market_signals"
require_relative "../../../../test/support/singleton_stub"

class Game::Market::ReviewTieTest < ActiveSupport::TestCase
  include AltSignalSeeds
  include MarketSignals
  include SingletonStub

  setup do
    forget_alt_signals!
    forget_tied_accounts!
    @alice = accounts_players(:player)
    @bob = accounts_players(:administrator)
    @moderator = accounts_players(:moderator)
    @now = Time.utc(2026, 11, 10, 0, 40)
  end

  def review(decision, staff: @moderator, one: @alice, other: @bob)
    Game::Market::ReviewTie.new.call(player: staff, account_token: one.token, other_token: other.token, decision:)
  end

  def reopen(staff: @moderator) = Game::Market::ReopenTie.new.call(player: staff, account_token: @bob.token, other_token: @alice.token)

  def refresh(now = @now) = Game::Market::RefreshAltSignals.new.call(now:).value!

  def published(event) = Rails.configuration.event_store.read.of_type([ event ]).count

  def seed_one_way_trades = 10.times { one_way_trade!(@alice, @bob, closed_at: @now - 2.days) }

  test "an unlinked pair stops being tied at once and stays so after a refresh, the tie row kept" do
    seed_one_way_trades
    refresh

    assert_difference -> { published(Game::Market::TieReviewed) }, 1 do
      review("unlinked").value!
    end

    assert_empty Game::Market::TiedAccounts.call(@alice)
    refresh(@now + 1.hour)
    assert_empty Game::Market::TiedAccounts.call(@bob)
    assert_equal 1, Game::Market::TiedAccount.count
    assert_empty Game::Market::UndecidedTies.call
  end

  test "an unlinked pair feeds no signal that reads ties" do
    tie_accounts!(@alice, @bob, "one_way_trades")
    review("unlinked").value!
    seed_one_way_trades
    given = nil
    record = ->(**arguments) { given = arguments.fetch(:ties).to_a; [] }

    stub_singleton(Game::Market::AltSignals::TiedBids, :call, record) { refresh }

    assert_empty given
  end

  test "a linked pair stays tied and leaves the undecided list" do
    tie_accounts!(@alice, @bob, "one_way_trades")
    tie_accounts!(@alice, @bob, "minimum_price_sales")
    assert_equal [ %w[one_way_trades minimum_price_sales] ], Game::Market::UndecidedTies.call.map(&:signals)

    review("linked").value!

    assert_equal [ @bob.id ], Game::Market::TiedAccounts.call(@alice)
    assert_empty Game::Market::UndecidedTies.call
  end

  test "undoing a decision restores the tie and lists the pair again" do
    tie_accounts!(@alice, @bob, "one_way_trades")
    review("unlinked").value!

    assert_difference -> { published(Game::Market::TieReopened) }, 1 do
      reopen.value!
    end

    assert_equal [ @bob.id ], Game::Market::TiedAccounts.call(@alice)
    assert_equal 1, Game::Market::UndecidedTies.call.size
  end

  test "a decision is refused to a player, on a pair with no tie and on a pair already decided, and there is nothing to undo without one" do
    assert_equal :tie_not_found, review("unlinked").failure

    tie_accounts!(@alice, @bob, "one_way_trades")
    assert_equal :staff_required, review("unlinked", staff: @alice).failure
    assert_equal :unknown_decision, review("maybe").failure
    assert_equal :tie_not_found, Game::Market::ReviewTie.new.call(player: @moderator, account_token: "z" * 24, other_token: @bob.token, decision: "linked").failure
    assert_equal :tie_not_reviewed, reopen.failure

    review("linked").value!

    assert_equal :tie_already_reviewed, review("unlinked").failure
    assert_equal :staff_required, reopen(staff: @alice).failure
    assert_equal [ @bob.id ], Game::Market::TiedAccounts.call(@alice)
  end

  test "a refresh announces an undecided tie when it appears and when it disappears, not while it stays" do
    seed_one_way_trades

    assert_difference -> { published(Game::Market::UndecidedTiesChanged) }, 1 do
      refresh
      refresh(@now + 1.hour)
    end

    assert_difference -> { published(Game::Market::UndecidedTiesChanged) }, 1 do
      refresh(@now + 10.days)
    end
  end

  test "a refresh announces nothing for a pair already decided" do
    tie_accounts!(@alice, @bob, "one_way_trades")
    review("unlinked").value!
    forget_tied_accounts!
    seed_one_way_trades

    assert_no_difference -> { published(Game::Market::UndecidedTiesChanged) } do
      refresh
    end
  end
end
