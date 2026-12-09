require "application_system_test_case"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_snapshots"
require_relative "../support/steam_sign_in"

class BackOfficeMarketHealthTest < ApplicationSystemTestCase
  include MarketListings
  include MarketSettings
  include MarketSnapshots
  include SteamSignIn

  setup do
    clear_snapshots
    Game::Market::Settings.delete_all
    open_market!(first_opened_at: 10.days.ago, alert_destroyed_share_basis_points: 4_000)
    @yesterday = Time.current.utc.to_date - 1
  end

  teardown { clear_snapshots }

  def visit_health_as(player)
    sign_in_browser(player.steam_id)
    visit back_office_market_health_path(locale: :en)
  end

  def alerting_snapshot(destroyed: 34) = snapshot!(@yesterday, created: 100, destroyed_total: destroyed)

  test "an administrator prepares the change, finds it prefilled with focus on the first field, and leaves without saving; ignoring the alert hides it until the indicator's value changes" do
    alerting_snapshot
    version = Game::Market::CurrentSettings.call
    visit_health_as(accounts_players(:administrator))

    within("[data-health-alert=destroyed_share]") do
      assert_text "raise the Rare stamp from 20 to 30"
      click_on "Prepare this change"
    end

    assert_selector "[data-market-settings-prepared]"
    assert_field "market_settings[stamp_rare]", with: "30", focused: true
    assert_field "market_settings[minimum_price_rare]", with: "89"
    visit back_office_market_health_path(locale: :en)

    assert_selector "[data-health-alert=destroyed_share]"
    assert_equal version, Game::Market::CurrentSettings.call

    within("[data-health-alert=destroyed_share]") { click_on "Ignore" }

    assert_no_selector "[data-health-alert=destroyed_share]", visible: :visible
    visit back_office_market_health_path(locale: :en)
    assert_no_selector "[data-health-alert=destroyed_share]", visible: :visible

    Game::Market::DailySnapshot.connection.execute("UPDATE game_market_daily_snapshots SET destroyed_total = 35")
    visit back_office_market_health_path(locale: :en)
    assert_selector "[data-health-alert=destroyed_share]"
  end
end
