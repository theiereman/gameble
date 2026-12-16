require "test_helper"
require_relative "../../../app/domains/game/test/support/squad_wars"
require_relative "../../../app/domains/market/test/support/market_fees"

# The Marché front: the stamps and commissions the roster paid inside the window, and nothing else the ledger holds.
class Game::WarFeesTest < ActiveSupport::TestCase
  include SquadWars
  include MarketFees

  setup do
    build_war
    mint_picoins(@ours + @theirs, 1_000, at: @monday - 1.day)
  end

  test "stamps and commissions paid in the window are summed per member and per side" do
    pay_fee(@ours.last, "stamp", 50, at: @monday + 2.days)
    pay_fee(@ours.last, "commission", 25, at: @monday + 3.days)
    pay_fee(@theirs.first, "commission", 100, at: @monday + 2.days)

    assert_equal [ 0, 0, 75 ], counters(side_figures(@our_side))
    assert_equal [ 0, 0, 100 ], counters(side_figures(@their_side))
    assert_equal [ 0, 0, 75 ], counters(member_figures(@our_side, @ours.last))
    assert_equal [ 0, 0, 0 ], counters(member_figures(@our_side, @ours.first))
  end

  test "other ledger movements, fees outside the window and a deleted player's fees count for nobody" do
    pay_fee(@ours.first, "stamp", 10, at: @monday - 1.hour)
    pay_fee(@ours.first, "stamp", 10, at: @monday + 7.days)
    pay_fee(@ours.first, "forfeit", 10, at: @monday + 1.day)
    pay_fee(@ours.last, "stamp", 40, at: @monday + 1.day)
    @ours.last.update!(deleted_at: Time.current, steam_id: nil)

    assert_equal [ [ 0, 0, 0 ], [ 0, 0, 0 ] ], war_figures.map { counters(it) }
  end
end
