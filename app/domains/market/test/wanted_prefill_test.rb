require "test_helper"

class Game::Market::WantedPrefillTest < ActiveSupport::TestCase
  def pick(choice, start) = Game::Market::WantedPrefill::Pick.new(choice, start)

  def line(ref, copies: 1, value: 50, stamp: 20, average: nil, orders: [])
    price = Game::Market::EditionPrices::Price.new(average:, sales_used: average ? 5 : 0)
    Game::Market::WantedTable::Line.new(card_season_id: 1, ref:, rarity: :rare, copies:, seekers: 1, backing: orders, price:, value:, minimum: 78, stamp:)
  end

  def prefill(lines, picked: {}, cap_left: 12_000, available: 1_000_000, sale_room: 100)
    Game::Market::WantedPrefill.call(lines, picked:, cap_left:, available:, sale_room:)
  end

  def choices(picks) = picks.values.map(&:choice)

  test "an auction opens at the lowest backing order's price so every order converts" do
    assert_equal pick("auction", "350"), prefill([ line("a", orders: [ 400, 350 ], average: 1_000) ])["a"]
  end

  test "it opens at the average with no order, else at the minimum, never under it" do
    assert_equal "1000", prefill([ line("a", average: 1_000) ])["a"].start
    assert_equal "78", prefill([ line("a") ])["a"].start
    assert_equal "78", prefill([ line("a", orders: [ 40 ]) ])["a"].start
  end

  test "it entrusts when the stamps cannot be paid and the copies fit under the cap" do
    assert_equal "entrust", prefill([ line("a") ], available: 19)["a"].choice
    assert_equal "auction", prefill([ line("a") ], cap_left: 10, available: 19)["a"].choice
  end

  test "it entrusts a line that does not fit the sale room left and auctions the next that fits" do
    picks = prefill([ line("a", copies: 2), line("b", average: 200), line("c") ], sale_room: 1)

    assert_equal %w[entrust auction entrust], choices(picks)
    assert_equal "200", picks["b"].start
  end

  test "it keeps a posted choice and a typed price" do
    picked = { "a" => pick("entrust", ""), "b" => pick("auction", "120"), "c" => pick("", "120") }
    picks = prefill([ line("a", orders: [ 900 ]), line("b", average: 500), line("c") ], picked:)

    assert_equal "entrust", picks["a"].choice
    assert_equal pick("auction", "120"), picks["b"]
    assert_equal pick("auction", "120"), picks["c"]
  end
end
