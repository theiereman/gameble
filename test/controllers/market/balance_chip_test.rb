require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../../app/domains/market/test/support/market_wallets"

class Market::BalanceChipTest < ActionDispatch::IntegrationTest
  include MarketWallets
  include SteamSignIn
  include Holdings
  include MarketSettings

  setup do
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    delete_market_settings!
  end

  def open_first_time!(**overrides) = open_market!(first_opened_at: Time.current, **overrides)

  def installed_app(components) = { "User-Agent" => "Hotwire Native iOS; Turbo Native iOS; bridge-components: [#{components}]" }

  def give(available:, committed:) = give_picoins(@player, available:, committed:)

  test "after the first opening a market sub-screen has the balance in the bar, on a phone too, and nowhere in the page" do
    open_first_time!
    give(available: 31_599, committed: 12_000)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_entrustment_path(locale: :en)

    assert_select ".top-bar__end a.balance-link.balance-link--phone[href=?]", market_path(locale: :en), 1 do
      assert_select ".visually-hidden", "Your balance, to the market:"
      assert_select ".balance-chip--bar .balance-chip__available .picoin-amount__figure", "31.5k"
      assert_select ".balance-chip--bar .balance-chip__available[aria-label=?]", "31,599 PiCoins"
    end
    assert_select ".balance-chip", 1
    assert_select ".balance-chip [style]", false
  end

  test "every screen of the market has the balance in the bar on a phone" do
    open_first_time!
    sign_in(@player)

    [ market_path(locale: :en), market_my_bids_path(locale: :en), market_my_sales_path(locale: :en), market_my_orders_path(locale: :en),
      market_buyers_path(locale: :en), market_shop_path(locale: :en), new_market_sale_path(locale: :en) ].each do |path|
      get path

      assert_response :success, path
      assert_select ".top-bar__end a.balance-link.balance-link--phone", 1, path
    end
  end

  test "an app whose bar shows the balance is given it on a market screen, and an empty one elsewhere" do
    open_first_time!
    give(available: 31_599, committed: 0)
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: @rare.card.slug), headers: installed_app("top-bar balance")

    assert_select "[data-controller='bridge--balance'] .balance-chip__available[aria-label=?]", "31,599 PiCoins"
    assert_select ".balance-chip", 1
    assert_html_fixture "native_balance", "[data-controller='bridge--balance']"

    get trades_path(locale: :en), headers: installed_app("top-bar balance")

    assert_select "[data-controller='bridge--balance']", 1
    assert_select ".balance-chip", false
  end

  test "an app installed before its bar showed the balance has none in the page either" do
    open_first_time!
    give(available: 31_599, committed: 12_000)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_entrustment_path(locale: :en), headers: installed_app("top-bar")

    assert_select "[data-controller='bridge--balance']", false
    assert_select ".balance-chip", false
  end

  test "a page outside the market keeps the bar chip off the phone" do
    open_first_time!
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".balance-chip", 1
    assert_select ".balance-link:not(.balance-link--phone) .balance-chip--bar", 1
  end

  test "a market closed after its first opening still shows the chip" do
    open_first_time!
    close_market!(first_opened_at: Time.current)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".balance-chip--bar", 1
  end

  test "before the first opening there is no chip and the wallet is not read" do
    open_market!
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".balance-chip", false
  end

  test "a visitor has no chip" do
    open_first_time!

    get home_path(locale: :en)

    assert_select ".balance-chip", false
  end

  test "a GET writes no wallet row" do
    open_first_time!
    sign_in(@player)

    assert_no_difference -> { wallet_count } do
      get home_path(locale: :en)
    end
    assert_select ".balance-chip__available .picoin-amount__figure", "0"
  end

  test "the answer to an entrustment shows the new available amount" do
    settings = open_first_time!
    hold(@player, @rare.id, 1)
    sign_in(@player)

    post market_entrustments_path(locale: :en), params: { settings: settings.token, selection: "#{@rare.card.slug}:#{@rare.season.number}=1" }

    assert_response :success
    assert_select ".balance-chip__available[aria-label=?]", "50 PiCoins"
  end
end
