require "test_helper"
require_relative "../support/market"
require_relative "../support/steam_sign_in"

# GET /:locale/exchanges: the trades tab and menu 03 open the sub-tab the player last used, the market the first
# time; a visitor reaches the market. The sub-tab bar sits on both sub-tabs' screens, for a player only.
class ExchangesControllerTest < ActionDispatch::IntegrationTest
  include MarketSettings
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
  end

  def subtabs = css_select("nav.exchanges-tabs[aria-label='Commerce'] a.exchanges-tabs__tab")

  test "the first time, the trades tab opens the market" do
    sign_in(@player)

    get exchanges_path(locale: :fr)

    assert_redirected_to market_path(locale: :fr)
    assert_response :found
  end

  test "once between friends is kept, the trades tab opens between friends" do
    Game::KeepExchangesTab.new.call(player: @player, tab: "friends").value!
    sign_in(@player)

    get exchanges_path(locale: :en)

    assert_redirected_to trades_path(locale: :en)
  end

  test "a visitor is sent to the market" do
    get exchanges_path(locale: :fr)

    assert_redirected_to market_path(locale: :fr)
  end

  test "between friends, the sub-tab bar names the market first, then between friends, the current one a page, each filling the frame under the bar" do
    sign_in(@player)

    get trades_path(locale: :fr)

    assert_equal [ "/fr/market", "/fr/trades" ], subtabs.pluck("href")
    assert_equal [ "Marché", "Entre amis" ], css_select(".exchanges-tabs__label").map(&:text)
    assert_equal [ nil, "page" ], subtabs.pluck("aria-current")
    assert_equal [ "exchanges-screen" ] * 2, subtabs.map { it["data-turbo-frame"] }
    assert_equal [ nil, nil ], subtabs.map { it["data-turbo-action"] }
    assert_select "turbo-frame#exchanges-screen[target=_top] section.trades", 1
    assert_select "turbo-frame#exchanges-screen nav.exchanges-tabs", 0
    assert_select "template[data-exchanges-arrival]", 0
    assert_select ".exchanges-tabs__tab svg.pixel-icon[aria-hidden=true]", 2
    assert_select "nav.exchanges-tabs[data-controller=exchanges-tabs][data-exchanges-tabs-current-value=friends]" \
      "[data-exchanges-tabs-kept-value=market][data-exchanges-tabs-url-value='/fr/exchanges/tab']"
    assert_select "#subtab-friends-badge.stream-slot", 1
    assert_select "#subtab-market-badge.stream-slot", 1
    assert_select ".exchanges-tabs__badge", 0
    assert_select "h1#trades-heading[tabindex='-1']"
    assert_select ".tab-bar a.tab-bar__tab[href='/fr/exchanges'][aria-current=page]", 1
  end

  test "a switch of sub-tab answers the frame with the screen, its title and the top bar that goes with it" do
    open_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    { market_path(locale: :en) => [ "market", "Market", 1 ], trades_path(locale: :en) => [ "friends", "Trades", 0 ] }.each do |path, (tab, label, balances)|
      get path, headers: { "Turbo-Frame" => "exchanges-screen" }

      assert_select "turbo-frame#exchanges-screen > template[data-exchanges-arrival=#{tab}][data-title]", 1, path do |(template)|
        bar = Nokogiri::HTML5.fragment(template.inner_html)
        assert_equal label, bar.at_css("header.top-bar")["data-screen-label"], path
        assert_equal balances, bar.css(".balance-link--phone").size, path
      end
    end
  end

  test "an Android app that comes back to the address a screen was opened at gets visits, one that follows the address gets the frame" do
    sign_in(@player)

    { "Gameble Android;" => [ "replace", nil ], "Gameble Android; follows-address;" => [ nil, "exchanges-screen" ] }.each do |app, (action, frame)|
      get trades_path(locale: :fr), headers: { "User-Agent" => "#{app} Hotwire Native Android; Turbo Native Android; bridge-components: [top-bar balance]" }

      assert_equal [ action ] * 2, subtabs.map { it["data-turbo-action"] }, app
      assert_equal [ frame ] * 2, subtabs.map { it["data-turbo-frame"] }, app
    end
  end

  test "the market screens carry the bar outside the market's frame, MARCHÉ current" do
    open_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    [ market_path(locale: :fr), market_my_bids_path(locale: :fr), market_my_sales_path(locale: :fr) ].each do |path|
      get path
      assert_response :success
      assert_equal [ "page", nil ], subtabs.pluck("aria-current"), path
      assert_select "turbo-frame#market-tab nav.exchanges-tabs", 0, path
      assert_select "nav.exchanges-tabs[data-exchanges-tabs-current-value=market]", 1, path
      assert_select ".tab-bar a.tab-bar__tab[href='/fr/exchanges'][aria-current=page]", 1, path
    end
    assert_select "h1#market-screen-heading[tabindex='-1']"
  end

  test "only the sub-tabs' own screens keep the sub-tab, so a screen opened from a notification leaves the trades tab where it was" do
    open_market!(first_opened_at: 1.day.ago)
    Game::KeepExchangesTab.new.call(player: @player, tab: "friends").value!
    sign_in(@player)
    keeping = "nav.exchanges-tabs[data-exchanges-tabs-kept-value=friends]"

    [ market_path(locale: :fr), trades_path(locale: :fr) ].each do |path|
      get path
      assert_select keeping, 1, path
    end
    [ market_path(locale: :fr, wanted: "1"), market_my_sales_path(locale: :fr), market_my_bids_path(locale: :fr), new_trade_path(locale: :fr) ].each do |path|
      get path
      assert_select "nav.exchanges-tabs", 1, path
      assert_select "nav.exchanges-tabs[data-exchanges-tabs-kept-value]", 0, path
    end
  end

  test "the market's teaser carries the bar too, for a player" do
    sign_in(@player)

    get market_path(locale: :en)

    assert_select "nav.exchanges-tabs[aria-label=Trade]", 1
    assert_select "h1.market-teaser__title[tabindex='-1']"
  end

  test "a visitor's market has no sub-tab bar and no tab bar" do
    get market_path(locale: :fr)
    assert_select "nav.exchanges-tabs", 0
    assert_select ".tab-bar", 0

    open_market!(first_opened_at: 1.day.ago)
    get market_path(locale: :fr)
    assert_select ".market-screen", 1
    assert_select "nav.exchanges-tabs", 0
    assert_select ".tab-bar", 0
  end

  test "a trade's board keeps the trades tab current, as a drill-down, and the bar hidden on the phone with the list" do
    sign_in(@player)

    get new_trade_path(locale: :en)

    assert_select ".tab-bar a.tab-bar__tab[href='/en/exchanges'][aria-current=true]", 1
    assert_select ".trades--board nav.exchanges-tabs", 1
  end
end
