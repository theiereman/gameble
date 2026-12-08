require "test_helper"
require_relative "../../../support/holdings"
require_relative "../../../support/market"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_listings"
require_relative "../../../support/lock_races"

# One seller with a single sale slot left lists twice at once, each on its own connection, so the test commits for real
# and removes what it wrote.
class Game::Market::SaleSlotRaceTest < ActiveSupport::TestCase
  include Holdings
  include LockRaces
  include MarketAuctions
  include MarketListings
  include MarketSettings

  self.use_transactional_tests = false

  setup do
    @seller = Accounts::Player.create!(steam_id: "76561197960299201", persona_name: "Last slot")
    @rare = catalog_card_seasons(:rare_card_one)
    @settings = open_market!
    hold(@seller, @rare.id, 2)
    fund!(@seller, 1_000)
    4.times { listing!(seller: @seller, card_season: @rare, starting_price: 78) }
  end

  teardown do
    purge_market_race([ @seller.id ], listing: Game::Market::Listing.where(seller_id: @seller.id).to_a, settings: @settings, card: @rare)
  end

  def list = -> do
    Game::Market::ListCard.new.call(player: Accounts::Player.find(@seller.id), card_season_id: @rare.id, starting_price: 78, duration_hours: 24,
      settings_token: @settings.token)
  end

  def table = -> do
    Game::Market::ApplyWantedChoices.new.call(player: Accounts::Player.find(@seller.id), settings_token: @settings.token,
      lines: [ { card_season_id: @rare.id, copies: 1, choice: "auction", starting_price: 78, duration_hours: 24 } ])
  end

  test "two sales at once with one slot left open one sale, the other refused for the slots" do
    results = together(list, list)

    assert_equal 1, results.count(&:success?)
    assert_equal :sale_slots_full, results.find(&:failure?).failure
    assert_equal 5, Game::Market::OpenSales.call(@seller)
  end

  test "a sale and a wanted-table auction at once with one slot left open one sale" do
    results = together(list, table)

    assert_equal 1, results.count(&:success?)
    assert_equal 5, Game::Market::OpenSales.call(@seller)
    assert_equal 1, Game::Holding.find_by!(player_id: @seller.id, card_season_id: @rare.id).reserved
  end
end
