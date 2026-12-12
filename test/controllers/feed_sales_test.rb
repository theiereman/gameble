require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_feed"
require_relative "../support/market_orders"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"

class FeedSalesTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include MarketAuctions
  include MarketFeed
  include MarketOrders
  include MarketSettings
  include SteamSignIn
  include Friendships

  setup do
    open_market!(first_opened_at: 1.day.ago)
    @buyer = accounts_players(:moderator)
    @buyer.update!(persona_name: "Sam")
    @legendary = catalog_card_seasons(:legendary_card_one)
    sale_entry!(@buyer, @legendary, 40_000)
  end

  def sentence = css_select(".feed__entry .feed__sentence").first.text.squish

  test "a sale reads the buyer, the game and the amount under the whole feed and under Sales, with its tag" do
    [ nil, "sales" ].each do |filter|
      get feed_path(locale: :en, filter:)

      assert_response :success
      assert_match(/\ASam bought Golden Crown for .*40,000/, sentence)
      assert_select ".feed__entry .picoin-amount", 2
      assert_select ".feed__headline-kicker", /\ABought for\s*40,000\z/
      assert_select ".feed__headline-kicker .picoin-amount .pixel-icon", 1
      assert_select ".feed__tag--sale", "Sale"
    end
    assert_select ".feed__filter[aria-current]", "Sales"
  end

  test "a sale made straight to a buy order reads the buyer and the order's price" do
    uncommon = catalog_card_seasons(:uncommon_card_one)
    fund!(@buyer, 1_000)
    serve!(order!(@buyer, uncommon, 400), uncommon, seller: accounts_players(:player))

    get feed_path(locale: :en, filter: "sales")

    assert_select ".feed__entry .feed__headline", text: /Bought for\s*400\b/
    assert_select ".feed__who .player-name", text: "Sam", count: 2
  end

  test "the French sentence and filter" do
    get feed_path(locale: :fr, filter: "sales")

    assert_select ".feed__filter[aria-current]", "Ventes"
    assert_select ".feed__tag--sale", "Vente"
    assert_match(/\ASam a acheté Couronne d'or pour /, sentence)
    assert_select ".feed__headline-kicker", /\AA acheté pour\s*40.000\z/
  end

  test "the buyer's name links for a viewer allowed on the profile and not for a private buyer" do
    get feed_path(locale: :en)
    assert_select ".feed__sentence a.player-name--linked", text: "Sam"

    @buyer.update!(visibility: "private")
    get feed_path(locale: :en)
    assert_select ".feed__entry", 1
    assert_select ".feed__sentence a.player-name--linked", 0
    assert_select ".feed__sentence .player-name", text: "Sam"
  end

  test "the buyer's title opens their star only for a viewer allowed on the profile" do
    wear_post(@buyer)
    Game::ChooseTitleDisplay.new.call(player: @buyer, display: "post").value!

    get feed_path(locale: :en)
    assert_select ".feed__sentence a.profile-title", ACTIVE_TITLE_TEXT

    @buyer.update!(visibility: "private")
    get feed_path(locale: :en)
    assert_select ".feed__sentence span.profile-title", ACTIVE_TITLE_TEXT
    assert_select ".feed__entry a.profile-title", false
  end

  test "a banned buyer's sale is gone" do
    @buyer.update_columns(banned_at: Time.current)

    get feed_path(locale: :en, filter: "sales")

    assert_select ".feed__entry", 0
  end

  test "the friends tab keeps a friend's purchase" do
    sign_in_new_player("76561197960287990")
    me = Accounts::PlayerDirectory.call.find_by!(steam_id: "76561197960287990")
    make_friends(me, @buyer)

    get feed_path(locale: :en, tab: "friends")

    assert_select ".feed__tag--sale", 1
  end

  test "the hub ticker never shows a sale" do
    assert_not_includes LiveStream::TICKER_KINDS, "sale"
    assert_empty LiveStream.ticker_items
  end
end
