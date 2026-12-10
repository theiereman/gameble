require "test_helper"

class Game::Market::WantedTotalsTest < ActiveSupport::TestCase
  Pick = Game::Market::WantedPrefill::Pick

  def line(ref, copies: 1, value: 50, stamp: 20)
    Game::Market::WantedTable::Line.new(card_season_id: 1, ref:, rarity: :rare, copies:, seekers: 1, backing: [], price: Game::Market::EditionPrices::NO_SALE,
      value:, minimum: 78, stamp:)
  end

  def totals(lines, picked, cap_left: 12_000, sale_room: 100)
    Game::Market::WantedTotals.call(lines, picked, cap_left:, sale_room:, basis_points: 1_000, titles: lines.to_h { [ it.ref, it.ref.upcase ] })
  end

  test "it adds the copies entrusted under the cap and the auctions with their commission and net" do
    lines = [ line("a", copies: 3), line("b", copies: 2, stamp: 10), line("c", copies: 2, value: 100) ]
    picked = { "a" => Pick.new("entrust", ""), "b" => Pick.new("auction", "1 000"), "c" => Pick.new("entrust", "") }
    sums = totals(lines, picked, cap_left: 250)

    assert_equal [ 250, 4 ], [ sums.now, sums.entrusted ]
    assert_equal [ 2, 2_000, 200, 1_800, 20 ], [ sums.listed, sums.listed_gross, sums.listed_commission, sums.listed_amount, sums.stamps ]
    assert_equal [ 1, [ "C" ], 0 ], [ sums.over, sums.over_titles, sums.over_slots ]
  end

  test "an auction without a valid start counts no proceeds but its stamps" do
    sums = totals([ line("a") ], { "a" => Pick.new("auction", "abc") })

    assert_equal [ 1, 0, 0, 20 ], [ sums.listed, sums.listed_gross, sums.listed_amount, sums.stamps ]
  end

  test "entrusting everything is priced at what fits under the cap" do
    assert_equal 150, totals([ line("a", copies: 2, value: 100), line("b") ], {}, cap_left: 160).all_entrust
  end

  test "the auctions beyond the sale room are counted" do
    lines = [ line("a", copies: 2), line("b") ]

    assert_equal 1, totals(lines, { "a" => Pick.new("auction", "100"), "b" => Pick.new("auction", "100") }, sale_room: 2).over_slots
  end
end
