require "test_helper"
require_relative "support/market_ledger_sales"
require_relative "support/market_signals"

class Game::Market::SaleRevenueTest < ActiveSupport::TestCase
  include MarketLedgerSales
  include MarketSignals

  setup do
    @alice = accounts_players(:player)
    @bob = accounts_players(:moderator)
    @carol = accounts_players(:administrator)
    @dave = accounts_players(:banned)
    @window = Time.utc(2026, 12, 14)...Time.utc(2026, 12, 21)
  end

  def revenue(seller_ids = [ @alice.id, @bob.id ], excluded_buyers: {})
    Game::Market::Port.sale_revenue(seller_ids:, window: @window, excluded_buyers:)
  end

  test "each seller's window sales add up at the gross price, before the commission" do
    ledger_sale!(@alice, @carol, 200, at: @window.begin + 1.day)
    ledger_sale!(@alice, @dave, 40, at: @window.begin + 2.days)
    ledger_sale!(@bob, @carol, 70, at: @window.begin + 3.days)

    assert_equal({ @alice.id => 240, @bob.id => 70 }, revenue)
  end

  test "sales before or after the window, by another seller, and the seller's own purchases count for nothing" do
    ledger_sale!(@alice, @carol, 50, at: @window.begin - 1.second)
    ledger_sale!(@alice, @carol, 50, at: @window.end)
    ledger_sale!(@carol, @alice, 80, at: @window.begin + 1.day)
    ledger_sale!(@dave, @bob, 90, at: @window.begin + 1.day)

    assert_equal({}, revenue)
  end

  test "a sale to an excluded buyer or to a tied account leaves the seller's other sales counted" do
    ledger_sale!(@alice, @bob, 100, at: @window.begin + 1.day)
    ledger_sale!(@alice, @carol, 30, at: @window.begin + 1.day)
    ledger_sale!(@alice, @dave, 60, at: @window.begin + 2.days)
    tie_accounts!(@alice, @dave, "minimum_price_sales")
    ledger_sale!(@bob, @dave, 25, at: @window.begin + 1.day)

    assert_equal({ @alice.id => 30, @bob.id => 25 }, revenue(excluded_buyers: { @alice.id => [ @alice.id, @bob.id ] }))
  end

  test "a sale to a tied account staff declared unlinked counts" do
    ledger_sale!(@alice, @dave, 60, at: @window.begin + 1.day)
    tie_accounts!(@alice, @dave, "minimum_price_sales")
    low, high = [ @alice.id, @dave.id ].sort
    Game::Market::TieReview.create!(low_account_id: low, high_account_id: high, decision: "unlinked", reviewer_id: @carol.id, reviewed_at: @window.begin)

    assert_equal({ @alice.id => 60 }, revenue)
  end

  test "an empty list of sellers answers no revenue" do
    assert_equal({}, revenue([]))
  end
end
