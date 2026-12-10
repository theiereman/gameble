require "test_helper"
require_relative "../../support/hidden_back_office"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_orders"
require_relative "../../support/market_snapshots"
require_relative "../../support/steam_sign_in"
require_relative "../../support/singleton_stub"
require_relative "../../../app/domains/market/test/support/market_records"
require_relative "../../../app/domains/market/test/support/market_archive"

module BackOffice
  class MarketHealthControllerTest < ActionDispatch::IntegrationTest
    include MarketRecords
    include MarketArchive
    include SingletonStub
    include HiddenBackOffice
    include MarketAuctions
    include MarketListings
    include MarketOrders
    include MarketSettings
    include MarketSnapshots
    include SteamSignIn

    setup do
      clear_snapshots
      delete_market_settings!
      @settings = open_market!(first_opened_at: 10.days.ago, alert_destroyed_share_basis_points: 4_000, income_days_target_epic: BigDecimal("1.5"))
      @yesterday = Time.current.utc.to_date - 1
    end

    def week_of_snapshots
      7.times do |ago|
        snapshot!(@yesterday - ago, created: 100, destroyed_total: 56, forfeited: 2, circulation: 4_000, picoins_per_active_player: 12_300,
          median_daily_earnings: 8_000, average_price_epic: 12_000, top_share_basis_points: 2_500)
      end
    end

    test "staff read the four indicators as 90-day series with their thresholds, prices in days of income one rarity at a time" do
      week_of_snapshots
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :fr)

      assert_select "#health-series h2", "SÉRIES · 90 JOURS"
      assert_select "#health-series figure.chart", 4
      assert_select "#health-chart-destroyed-share h3", "DÉTRUITS / FRAPPÉS · 30 J GLISSANTS"
      assert_select "#health-chart-destroyed-share .chart__legend-item", text: /ALERTE 40/
      assert_select "#health-chart-destroyed-share tbody tr", 90
      assert_select "#health-chart-picoins-per-player .chart__legend", false
      assert_select "#health-chart-days-of-income h3", "PRIX EN JOURS DE REVENU · Épique"
      assert_select "#health-chart-days-of-income .chart__legend-item", text: /CIBLE 1,5/
      assert_select ".market-health__rarity-chips [aria-current]", "Épique"
      assert_select ".market-health__rarity-chips a", 4
      assert_select ".chart__staff-flag", false

      series = JSON.parse(css_select("#health-chart-destroyed-share").first["data-chart-series-value"])
      assert_equal "indicator_share", series["kind"]
      assert_equal [ 40.0 ], series["series"]["threshold"].uniq

      get back_office_market_health_path(locale: :en, rarity: "legendary")
      assert_select ".market-health__rarity-chips [aria-current]", "Legendary"
      assert_select "#health-chart-days-of-income .chart__legend", false

      get back_office_market_health_path(locale: :en, rarity: "unknown")
      assert_select ".market-health__rarity-chips [aria-current]", "Epic"
    end

    test "the days of income summary reads the chosen rarity's latest figure" do
      7.times do |ago|
        snapshot!(@yesterday - ago, created: 100, destroyed_total: 56, median_daily_earnings: 8_000, average_price_epic: 12_000, average_price_rare: 6_000)
      end
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :en)
      assert_select "#health-chart-days-of-income .chart__summary", /1\.5 d/

      get back_office_market_health_path(locale: :en, rarity: "rare")
      assert_select "#health-chart-days-of-income h3", "PRICE IN DAYS OF INCOME · Rare"
      assert_select "#health-chart-days-of-income .chart__summary", /0\.8 d/
    end

    test "staff read each indicator with its three lines, the reconciliation, the snapshot and the oldest due listing" do
      week_of_snapshots
      listing!(seller: accounts_players(:player), card_season: catalog_card_seasons(:common_card_one), ends_at: 15.minutes.ago)
      fund!(accounts_players(:player), 1_000)
      order!(accounts_players(:player), catalog_card_seasons(:rare_card_one), 300, expires_at: 25.minutes.ago)
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :en)

      assert_response :success
      assert_select "h1", "The economy's health"
      assert_select "[data-health-indicator]", 4
      assert_select "[data-health-indicator=destroyed_share][data-health-state=read]" do
        assert_select ".market-health__value", "56%"
        assert_select ".market-health__threshold", /Alert below 40%/
        assert_select ".market-health__line", 3
      end
      assert_select "[data-health-indicator=picoins_per_player] .market-health__value", "12.3k"
      assert_select "[data-health-indicator=top_share] .market-health__value", "25%"
      assert_select "[data-health-rarity=epic]" do
        assert_select "td", "1.5 d"
      end
      assert_select "[data-health-reconciliation]", /balanced/
      assert_select "[data-health-snapshot] .market-health__fact", 6
      assert_select "[data-health-snapshot]", /56 \(2 of them forfeited\)/
      assert_select "[data-health-oldest-due]", /15 minutes/
      assert_select "[data-health-oldest-due-order]", "The oldest buy order due to expire is 25 minutes overdue."
      assert_select "[style]", false
    end

    test "with no snapshot each indicator says it has not enough data" do
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :fr)

      assert_select "[data-health-state=no-data]", 4
      assert_select "[data-health-indicator] .market-health__no-data", text: "Pas encore assez de données", count: 4
      assert_select "[data-health-reconciliation]", /Pas encore assez de données/
      assert_select "[data-health-oldest-due]", /Aucune annonce/
      assert_select "[data-health-oldest-due-order]", "Aucun ordre d'achat n'est à expirer."

      get back_office_market_health_path(locale: :en)

      assert_select "[data-health-state=no-data]", 4
      assert_select "[data-health-indicator] .market-health__no-data", text: "Not enough data yet", count: 4
    end

    test "a reconciliation that found a difference says so" do
      snapshot!(@yesterday, reconciliation_balanced: false, wallet_differences: 2, circulation_difference: -30)
      sign_in(accounts_players(:administrator))

      get back_office_market_health_path(locale: :en)

      assert_select ".market-health__difference", /2 wallets off.*-30 PiCoins/
    end

    test "both market pages lead to each other" do
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :en)
      assert_select "nav.market-navigation a[href='/en/back-office/market'][aria-current]", false
      assert_select "nav.market-navigation a[href='/en/back-office/market/health'][aria-current=page]"

      get back_office_market_path(locale: :en)
      assert_select "nav.market-navigation a[href='/en/back-office/market/health']"
      assert_select "nav.market-navigation a[href='/en/back-office/market'][aria-current=page]"
    end

    test "the page writes nothing" do
      week_of_snapshots
      sign_in(accounts_players(:moderator))

      assert_no_difference -> { daily_snapshot_count + market_settings_count } do
        get back_office_market_health_path(locale: :en)
      end
    end

    test "a player and a visitor see an unknown address" do
      get back_office_market_health_path(locale: :en)
      assert_unknown_address

      sign_in(accounts_players(:player))
      get back_office_market_health_path(locale: :en)
      assert_unknown_address
    end

    def alerting_snapshot = snapshot!(@yesterday, created: 100, destroyed_total: 34, picoins_per_active_player: 1)

    test "an indicator past its threshold is framed and states the proposal, with both actions for an administrator" do
      alerting_snapshot
      sign_in(accounts_players(:administrator))

      get back_office_market_health_path(locale: :en)

      assert_select "[data-health-indicator=destroyed_share].market-health__tile--alert[data-controller=alert-ignore]" \
        "[data-alert-ignore-key-value=destroyed_share][data-alert-ignore-value-value='3400']" do
        assert_select "[data-health-alert=destroyed_share] .market-health__proposal", /raise the Rare stamp from 20 to 30.*minimum price rises to 89/
        assert_select "a[href=?]", "/en/back-office/market?prepare=destroyed_share#market-settings", text: "Prepare this change"
        assert_select "button[data-action='alert-ignore#ignore']", "Ignore"
      end
      assert_select "[data-health-indicator=top_share].market-health__tile--alert", false
    end

    test "the alerting indicator's tile the browser tests are mounted on" do
      travel_to Time.utc(2026, 6, 1, 12)
      snapshot!(Date.new(2026, 5, 31), created: 100, destroyed_total: 34, picoins_per_active_player: 1)
      sign_in(accounts_players(:administrator))

      get back_office_market_health_path(locale: :en)

      assert_html_fixture "market_health_alert", "[data-health-indicator=destroyed_share]"
    end

    test "the destroyed share alert says when the Archive shop already sells at its most" do
      alerting_snapshot
      sign_in(accounts_players(:administrator))

      get back_office_market_health_path(locale: :en)
      assert_select "[data-health-alert=destroyed_share]", text: /lower the entrustment amounts/, count: 0

      stub_singleton(Game::Market::ArchivePrices, :at_ceiling?, ->(*) { true }) { get back_office_market_health_path(locale: :en) }
      assert_select "[data-health-alert=destroyed_share] .market-health__proposal", /already sells at 10 times the reference.*lower the entrustment amounts/
    end

    test "the Archive shop's week reads its sell-through, its coefficient and its prices" do
      stock!(catalog_card_seasons(:rare_card_one))
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :en)

      assert_select "[data-health-archive-week] p", "Editions listed: 1. Sold out: 0. Copies sold since Monday: 0."
      assert_select "[data-health-archive-week] p", /\ACoefficient 6: Common .*, Uncommon .*, Rare /
    end

    test "a moderator sees the alert and its proposal without the actions" do
      alerting_snapshot
      sign_in(accounts_players(:moderator))

      get back_office_market_health_path(locale: :fr)

      assert_select "[data-health-alert=destroyed_share] .market-health__proposal", /relever le timbre Rare/
      assert_select "[data-health-alert=destroyed_share] a", false
      assert_select "[data-health-alert=destroyed_share] button", false
      assert_select "[data-health-alert=destroyed_share]", /Seul un administrateur/
    end

    test "no alert on a tile whose last point is null" do
      snapshot!(@yesterday, created: 0, destroyed_total: 0)
      sign_in(accounts_players(:administrator))

      get back_office_market_health_path(locale: :en)

      assert_select "[data-health-alert]", false
      assert_select ".market-health__tile--alert", false
    end
  end
end
