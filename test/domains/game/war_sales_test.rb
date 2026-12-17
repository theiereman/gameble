require "test_helper"
require_relative "../../../app/domains/game/test/support/squad_wars"
require_relative "../../../app/domains/market/test/support/market_ledger_sales"
require_relative "../../../app/domains/market/test/support/market_signals"

# The Marché front: the gross price of what each member sold on the market inside the window, to a buyer outside their own side.
class Game::WarSalesTest < ActiveSupport::TestCase
  include SquadWars
  include MarketLedgerSales
  include MarketSignals

  setup do
    build_war
    @stranger = accounts_players(:moderator)
  end

  test "the gross price of the window's sales is summed per member and per side, a sale to the other side included" do
    ledger_sale!(@ours.last, @stranger, 200, at: @monday + 2.days)
    ledger_sale!(@ours.last, @theirs.first, 50, at: @monday + 3.days)
    ledger_sale!(@theirs.first, @stranger, 100, at: @monday + 2.days)

    assert_equal [ 0, 0, 250 ], counters(side_figures(@our_side))
    assert_equal [ 0, 0, 100 ], counters(side_figures(@their_side))
    assert_equal [ 0, 0, 250 ], counters(member_figures(@our_side, @ours.last))
    assert_equal [ 0, 0, 0 ], counters(member_figures(@our_side, @ours.first))
  end

  test "a sale to a squadmate, to a tied account, outside the window or by a deleted member counts for nobody" do
    ledger_sale!(@ours.first, @ours.last, 300, at: @monday + 1.day)
    tie_accounts!(@theirs.first, @stranger, "one_way_trades")
    ledger_sale!(@theirs.first, @stranger, 400, at: @monday + 1.day)
    ledger_sale!(@ours.first, @stranger, 20, at: @monday - 1.hour)
    ledger_sale!(@ours.first, @stranger, 20, at: @monday + 7.days)
    ledger_sale!(@theirs.last, @stranger, 40, at: @monday + 1.day)
    @theirs.last.update!(deleted_at: Time.current, steam_id: nil)

    assert_equal [ [ 0, 0, 0 ], [ 0, 0, 0 ] ], war_figures.map { counters(it) }
  end
end
