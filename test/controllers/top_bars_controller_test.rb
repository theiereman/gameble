require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/market"

class TopBarsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include MarketSettings

  test "a player reads the top bar's values again, for the chip, the rarities and the menu's badge" do
    sign_in accounts_players(:player)

    get top_bar_path(locale: :en), as: :turbo_stream

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    assert_select "turbo-stream[action=replace][target=packs-chip] template"
    assert_select "turbo-stream[action=replace][target=rarity-counter] template"
    assert_select "turbo-stream[action=update][target=player-menu-badge] template"
    assert_select "turbo-stream[target=player-menu-staff-queue-badge]", 0
  end

  test "a staff account reads its Back-office line's count again with the chip's badge" do
    Accounts::ReportPlayer.new.call(reporter: accounts_players(:administrator), reported: accounts_players(:player), reason: "cheating").value!
    sign_in accounts_players(:moderator)

    get top_bar_path(locale: :en), as: :turbo_stream

    assert_select "turbo-stream[action=update][target=player-menu-badge] .player-chip__badge", "1"
    assert_select "turbo-stream[action=update][target=player-menu-staff-queue-badge] .menu-item__badge--alert", "1"
  end

  test "an app with the native bar reads the values it reports from the same refresh" do
    sign_in accounts_players(:player)

    get top_bar_path(locale: :en), as: :turbo_stream, headers: { "User-Agent" => "Hotwire Native iOS; bridge-components: [top-bar]" }

    assert_response :success
    assert_select "turbo-stream[action=replace][target=packs-chip] template"
    assert_select "turbo-stream[action=update][target=player-menu-badge] template"
    assert_select "turbo-stream[action=update][target=tab-trades-badge] template"
    assert_select "turbo-stream[action=update][target=tab-duels-badge] template"
    assert_select "turbo-stream[action=update][target=player-menu-invitations-badge] template"
  end

  test "an app whose bar shows the balance reads it from the same refresh" do
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago)
    sign_in accounts_players(:player)

    get top_bar_path(locale: :en), as: :turbo_stream, headers: { "User-Agent" => "Hotwire Native iOS; bridge-components: [top-bar balance]" }

    assert_select "turbo-stream[action=update][targets='.balance-chip'] .balance-chip__available[aria-label='0 PiCoins']"
  end

  test "a page without the native bar has no tab badges to refresh" do
    sign_in accounts_players(:player)

    get top_bar_path(locale: :en), as: :turbo_stream

    assert_select "turbo-stream[target=tab-trades-badge], turbo-stream[target=tab-duels-badge], turbo-stream[target=player-menu-invitations-badge]", 0
  end

  test "a visitor is refused" do
    get top_bar_path(locale: :en), as: :turbo_stream

    assert_not_equal 200, response.status
  end
end
