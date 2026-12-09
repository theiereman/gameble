require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_orders"
require_relative "../support/market_listings"
require_relative "../support/holdings"
require_relative "../support/market_sales"

class MarketOrdersSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSales
  include MarketSettings

  setup do
    @player = accounts_players(:player)
    Game::Market::Settings.delete_all
    open_market!(first_opened_at: 1.day.ago)
    fund!(@player, 1_000)
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end

  def available(amount) = ".balance-chip--bar .balance-chip__available[aria-label='#{amount} PiCoins']"

  def committed(text) = assert_selector(".balance-chip--bar .balance-chip__committed .visually-hidden", text:, visible: :all)

  def recent_rows = "section[aria-labelledby=my-orders-recent-heading] .market-row"

  test "a player places an order from the card detail, finds it under MY ORDERS and cancels it free" do
    sign_in_through_the_site(@player)

    visit card_path(locale: :en, slug: "blue-depths")
    find("a.button--primary", text: /place an order/i).click

    assert_selector "h1#order-form-heading", text: "Blue Depths"
    assert_selector ".order-form__card .card"
    fill_in "order-price", with: "300"
    assert_selector ".order-form__submit", text: /300/
    find(".order-form__submit").click

    assert_selector "#order-result-heading:focus", text: "ORDER PLACED ON Blue Depths"
    assert_selector "section[aria-labelledby=my-orders-in-progress-heading] .market-row", text: "Blue Depths"
    assert_selector available(700)
    committed("300 committed")

    find("button[aria-label='Cancel the order, Blue Depths']").click
    order = Game::Market::Order.sole
    assert_selector "dialog#cancel-order-#{order.token}[open] h2:focus", text: "CANCEL THIS ORDER?"
    within("dialog#cancel-order-#{order.token}") { click_button "CANCEL THE ORDER" }

    assert_text "Order cancelled: your 300 PiCoins are returned to you."
    assert_selector recent_rows, count: 1
    assert_selector recent_rows, text: /Blue Depths.*CANCELLED.*PiCoins returned/m
    assert_no_selector "section[aria-labelledby=my-orders-in-progress-heading]"
    assert_no_selector ".empty-state__line", text: "You have placed no order."
    assert_selector available("1,000")
    committed("0 committed")
  end

  test "on a phone the chip row scrolls MY ORDERS into view, merged into the panel" do
    sign_in_through_the_site(@player)
    resize_to 360, 780
    visit market_my_orders_path(locale: :fr)

    assert_selector ".market-screen__chips .tabs__tab--current", text: "MES ORDRES"
    eventually("the current chip shows whole, clear of the fade, and covers the panel's edge") do
      evaluate_script(<<~JS)
        (() => {
          const row = document.querySelector(".market-screen__chips")
          const chip = row.querySelector(".tabs__tab--current").getBoundingClientRect()
          const edges = row.getBoundingClientRect()
          const panel = row.nextElementSibling.getBoundingClientRect()
          return chip.left >= edges.left && Math.round(chip.right) <= edges.right - 32 && chip.bottom > panel.top && chip.bottom <= edges.bottom && row.scrollHeight === row.clientHeight
        })()
      JS
    end
  end

  def open_bell
    find(".bell__button").click
    assert_selector "#bell-panel:popover-open"
  end

  test "the wanted cards on sale are one bell line, read once marked read on reload" do
    lister = accounts_players(:administrator)
    [ :portal_one, :rare_card_one ].each do |name|
      order!(@player, catalog_card_seasons(name), 300)
      listing = listing!(seller: lister, card_season: catalog_card_seasons(name), starting_price: 200)
      Game::Market::Notice.record(player_id: @player.id, listing_id: listing.id, kind: "wanted", amount: 200)
    end
    Game::Market::RebuildWanted.new.call(player: @player).value!
    sign_in_through_the_site(@player)

    open_bell
    within("#bell-panel") do
      assert_selector ".bell__line[data-bell-read=false]", text: "2 cards you are looking for are on sale."
      click_button "Mark all as read"
    end
    eventually("the read reaches the server") { Game::BellRead.exists?(player_id: @player.id, key: "wanted:grouped") }

    visit home_path(locale: :en)
    open_bell

    assert_selector "#bell-panel .bell__line[data-bell-key^='wanted:grouped:'][data-bell-read=true]", visible: :all
  end
end
