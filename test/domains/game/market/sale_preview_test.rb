require "test_helper"
require_relative "../../../support/holdings"
require_relative "../../../support/market"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_listings"
require_relative "../../../support/market_orders"

class Game::Market::SalePreviewTest < ActiveSupport::TestCase
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    @settings = open_market!(commission_basis_points: 1_000, increment_basis_points: 500)
  end

  def preview(price, orders = []) = Game::Market::SalePreview.call(starting_price: price, settings: @settings, order_prices: orders)

  test "the commission and the amount received are the auction math's at the version's percent" do
    assert_equal [ 130, 1_170 ], preview(1_300).to_h.values_at(:commission, :received)
    assert_equal [ 129, 1_170 ], [ preview(1_299).commission, preview(1_300).received ]
  end

  test "an empty or invalid start has no figure" do
    assert_equal Game::Market::SalePreview::EMPTY, preview(nil, [ 400 ])
    assert_equal Game::Market::SalePreview::EMPTY, preview(0, [ 400 ])
  end

  test "no figure beyond the integers a browser reads exactly" do
    ceiling = Game::Market::SalePreview::SAFE_INTEGER

    assert_equal ceiling - ceiling / 10, preview(ceiling).received
    assert_nil preview(ceiling + 1).commission
    assert_nil preview(ceiling + 1).received
  end

  test "the auction opens at the runner-up raised by an increment, capped by the best, over the orders at or above the start" do
    assert_equal({ opening: 368, left: [ 280 ] }, preview(300, [ 280, 400, 350 ]).to_h.slice(:opening, :left))
    assert_equal({ opening: 400, left: [ 350, 280 ] }, preview(400, [ 400, 350, 280 ]).to_h.slice(:opening, :left))
    assert_equal({ opening: 368, left: [ 280 ] }, preview(350, [ 400, 350, 280 ]).to_h.slice(:opening, :left))
    assert_equal({ opening: 360, left: [] }, preview(300, [ 360, 350 ]).to_h.slice(:opening, :left))
  end

  test "every order is left open and no price is named above them all" do
    assert_equal({ opening: nil, left: [ 400, 350, 280 ] }, preview(500, [ 400, 350, 280 ]).to_h.slice(:opening, :left))
  end

  test "an edition without orders names no opening" do
    assert_equal({ opening: nil, left: [] }, preview(300).to_h.slice(:opening, :left))
  end

  test "the prefilled start is the lowest order's price raised to the minimum, and none without orders" do
    assert_equal 280, Game::Market::SalePreview.prefilled_start([ 400, 280 ], 100)
    assert_equal 300, Game::Market::SalePreview.prefilled_start([ 400, 250 ], 300)
    assert_nil Game::Market::SalePreview.prefilled_start([], 300)
  end

  def list_against_orders(prices, start)
    hold(@seller, @rare.id, 1)
    fund!(@seller, 5_000)
    orders = prices.map { |price| order!(buyer!.tap { fund!(it, 2_000) }, @rare, price) }
    listing = Game::Market::ListCard.new.call(player: @seller, card_season_id: @rare.id, starting_price: start, duration_hours: 24,
      settings_token: @settings.token).value!
    [ listing, orders.select { it.reload.status == "open" }.map(&:price).sort.reverse ]
  end

  test "the price the preview opens at is the one ListCard gives the listing, and the orders it leaves are the ones left open" do
    prices = [ 900, 700, 500 ]
    expected = preview(700, prices)

    listing, left = list_against_orders(prices, 700)

    assert_equal 735, expected.opening
    assert_equal expected.opening, listing.current_price
    assert_equal expected.left, left
  end

  test "an auction no order reaches opens at its start, as the preview says" do
    prices = [ 900, 700 ]
    expected = preview(1_000, prices)

    listing, left = list_against_orders(prices, 1_000)

    assert_nil expected.opening
    assert_equal 1_000, listing.current_price
    assert_equal expected.left, left
  end

  test "the commission it shows is the one the settlement takes" do
    winner = accounts_players(:moderator)
    hold(@seller, @rare.id, 1, reserved: 1)
    listing = listing!(seller: @seller, card_season: @rare, starting_price: 20_000, ends_at: 1.minute.ago)
    fund!(winner, 50_000)
    lead!(listing, winner, 40_000, price: 31_517)

    Game::Market::CloseAuction.new.call(player: @seller, listing_id: listing.id).value!

    taken = -Game::Market::LedgerEntry.find_by!(listing_id: listing.id, player_id: @seller.id, kind: "commission").available_delta
    assert_equal preview(31_517).commission, taken
    assert_equal preview(31_517).received, Game::Market::Wallet.find_by!(player_id: @seller.id).available
  end
end
