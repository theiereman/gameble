require "test_helper"
require_relative "../support/market"
require_relative "../support/market_snapshots"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/market/test/support/market_notices"

class MarketExchangePreviewTest < ActionDispatch::IntegrationTest
  include MarketNotices
  include MarketSettings
  include MarketSnapshots
  include SteamSignIn

  setup do
    clear_snapshots
    forget_chart_publications!
    open_market!(first_opened_at: 40.days.ago)
    @yesterday = Time.current.utc.to_date - 1
  end

  teardown { clear_snapshots }

  def publish(kind) = Game::Market::PublishChart.new.call(player: accounts_players(:administrator), kind:).value!

  def priced_month
    30.times do |ago|
      snapshot!(@yesterday - ago, created: 10_000, destroyed_total: 5_600, circulation: 412_600_000, median_daily_earnings: 1_000,
        average_price_common: 500, average_price_epic: 10_000)
    end
  end

  def preview = css_select("a.exchange-preview").first

  test "every market tab shows one line with the PiCoins in circulation, linking to the exchange" do
    priced_month
    publish("reactor")
    publish("rarity_prices")
    sign_in(accounts_players(:player))

    [ market_path(locale: :en), market_my_bids_path(locale: :en), market_my_sales_path(locale: :en) ].each do |path|
      get path

      assert_select "a.exchange-preview[href=?]", market_exchange_path(locale: :en)
    end
    assert_select ".market-screen__chips a[href=?]", market_exchange_path(locale: :en), false
    assert_select "a.exchange-preview .exchange-preview__title", "THE BROTHERHOOD'S EXCHANGE"
    assert_select "a.exchange-preview .exchange-preview__circulation", /412.6M\s+in circulation/
    assert_select "a.exchange-preview .exchange-preview__open", "SEE THE EXCHANGE"
    assert_select "a.exchange-preview .chart, a.exchange-preview a, a.exchange-preview button", false
    assert_select "[style]", false
  end

  test "only the published charts appear, and nothing while none is" do
    priced_month

    get market_path(locale: :en)
    assert_nil preview

    publish("rarity_prices")
    get market_path(locale: :en)
    assert_select "a.exchange-preview .exchange-preview__open"
    assert_select ".exchange-preview__circulation", false

    publish("reactor")
    get market_path(locale: :en)
    assert_select ".exchange-preview__circulation", /412.6M/
  end

  test "staff see the unpublished circulation in the preview, as on the exchange" do
    priced_month
    sign_in(accounts_players(:moderator))

    get market_path(locale: :en)

    assert_select ".exchange-preview__circulation", /412.6M/
  end
end
