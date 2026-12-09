require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_orders"
require_relative "../support/market_row_pages"

class MarketWantedCopiesSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketOrders
  include MarketRowPages
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    @epic = catalog_card_seasons(:portal_one)
    Game::Market::Settings.delete_all
    open_market!(first_opened_at: 1.day.ago)
    hold(@seller, @rare.id, 1)
    hold(@seller, @epic.id, 1)
    buyer = accounts_players(:administrator)
    fund!(buyer, 10_000)
    order!(buyer, @rare, 900)
    Game::Market::RebuildWanted.new.call(player: buyer).value!
    Game::Market::Wanted.insert_all([ { player_id: accounts_players(:moderator).id, card_id: @rare.card_id, reason: "goal", rarities: nil } ])
    sign_in_browser(@seller.steam_id)
  end

  test "See all opens the sale grid on the wanted copies, and the chip lets the others back" do
    visit market_buyers_path(locale: :en)
    within(".wanted-panel__foot") { click_link "See all" }

    assert_selector "[role=option]", count: 1
    assert_selector "#sale-results-status", text: "1 card wanted by other players"

    find(".filter-chip", text: "WANTED BY OTHERS · 1").click

    assert_selector "[role=option]", count: 2
    assert_no_selector "#sale-results-status", text: /wanted by other players/

    find(".filter-chip", text: "WANTED BY OTHERS · 1").click
    assert_selector "[role=option]", count: 1
    click_on "Clear filters"

    assert_selector "[role=option]", count: 2
    assert_no_selector "input[name='filter[wanted]']:checked", visible: :all
  end

  test "the sought list loads its next page as the player scrolls to its end" do
    Game::Market::Wanted.insert_all([ { player_id: accounts_players(:moderator).id, card_id: @epic.card_id, reason: "goal", rarities: nil } ])

    with_row_page_size(1) do
      visit market_buyers_path(locale: :en)
      scroll_to find("#wanted-pages", visible: :all)

      assert_selector "#wanted-tiles .wanted-panel__tile", count: 2
      assert_selector "#wanted-tiles .wanted-panel__tile", text: /portal/i
      assert_no_selector "#wanted-pages a[rel=next]", visible: :all
    end
  end
end
