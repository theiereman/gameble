require "application_system_test_case"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_feed"
require_relative "../support/market_orders"

class MarketFeedSystemTest < ApplicationSystemTestCase
  include MarketAuctions
  include MarketFeed
  include MarketOrders
  include MarketSettings

  setup do
    open_market!(first_opened_at: 1.day.ago)
    @buyer = accounts_players(:moderator)
    @buyer.update!(persona_name: "Sam")
    sale_entry!(@buyer, catalog_card_seasons(:legendary_card_one), 40_000)
  end

  test "a sale shows under everything and under sales with a linked name, and a private buyer's name has no link" do
    visit feed_path(locale: :en)
    assert_selector ".feed__entry .feed__headline", text: /Bought for\s*40,000\s*Golden Crown/i
    assert_selector ".feed__who a.player-name--linked", text: "Sam"

    click_on "Sales"
    assert_selector ".feed__filter[aria-current=true]", text: /sales/i
    assert_selector ".feed__tag--sale", text: /\Asale\z/i

    @buyer.update!(visibility: "private")
    visit feed_path(locale: :en, filter: "sales")
    assert_selector ".feed__who .player-name", text: "Sam"
    assert_no_selector ".feed__who a.player-name--linked"
  end

  test "a sale once made straight to a buy order still shows in the feed with the buyer and the order's price" do
    uncommon = catalog_card_seasons(:uncommon_card_one)
    fund!(@buyer, 1_000)
    serve!(order!(@buyer, uncommon, 400), uncommon, seller: accounts_players(:player))

    visit feed_path(locale: :en, filter: "sales")
    assert_selector ".feed__entry .feed__headline", text: /Bought for\s*400\b/i
    assert_selector ".feed__who .player-name", text: "Sam", count: 2
  end
end
