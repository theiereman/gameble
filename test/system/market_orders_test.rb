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

  def served_by_ada!(order, card_season)
    serve!(order, card_season, seller: accounts_players(:moderator).tap { it.update!(persona_name: "Ada") })
  end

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

  test "the form lists what is for sale now, and reopened from MY ORDERS reprices the running order in place" do
    seller = accounts_players(:moderator).tap { it.update!(persona_name: "Ada") }
    first = listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), current_price: 40, hours: 2)
    second = listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), current_price: 60, hours: 24)
    sign_in_through_the_site(@player)

    visit new_market_card_order_path(locale: :en, slug: "blue-depths")

    assert_selector "#order-form-available", text: "AVAILABLE NOW"
    assert_selector ".order-listing", count: 2
    assert_selector "a.button--link[href='#{market_listing_path(locale: :en, token: first.token)}']", text: "SEE THE LISTING"
    assert_selector "a.button--link[href='#{market_listing_path(locale: :en, token: second.token)}']", text: "SEE THE LISTING"
    fill_in "order-price", with: "300"
    find(".order-form__submit").click

    assert_selector "#order-result-heading:focus", text: "ORDER PLACED ON Blue Depths"
    find("section[aria-labelledby=my-orders-in-progress-heading] a.market-row__title", text: "Blue Depths").click

    assert_field "order-price", with: "300"
    assert_selector ".order-form__submit", text: /UPDATE THE ORDER/
    assert_no_selector ".order-form__panel a[href='#{market_my_orders_path(locale: :en)}']"
    assert_selector ".top-bar__phone-back", text: "My orders", visible: :all

    fill_in "order-price", with: "400"
    find(".order-form__submit").click

    assert_text "Order on Blue Depths updated: 400 PiCoins held."
    assert_field "order-price", with: "400"
    assert_selector available(600)
    committed("400 committed")
  end

  test "an order served before the market sold Rare and above, an expired and a cancelled one show under RECENTLY ENDED with what became of them" do
    served = order!(@player, catalog_card_seasons(:uncommon_card_one), 300)
    served_by_ada!(served, catalog_card_seasons(:uncommon_card_one))
    order!(@player, catalog_card_seasons(:common_card_one), 200, expires_at: 1.minute.ago)
    Game::Market::ExpireDueOrdersJob.perform_now
    cancelled = order!(@player, catalog_card_seasons(:rare_card_one), 100)
    Game::Market::CancelOrder.new.call(player: @player, order_id: cancelled.id).value!
    sign_in_through_the_site(@player)

    visit market_my_orders_path(locale: :en)

    assert_selector "#my-orders-recent-heading", text: "RECENTLY ENDED"
    assert_selector recent_rows, count: 3
    assert_selector recent_rows, text: /Green Hills.*SERVED.*Sold by Ada · Uncommon S1/m
    assert_selector recent_rows, text: /Tin Soldier.*EXPIRED.*PiCoins returned/m
    assert_selector recent_rows, text: /Blue Depths.*CANCELLED.*PiCoins returned/m
    assert_no_selector "#{recent_rows} button"
    assert_selector available(700)
  end

  test "an order marked served after the page drew is refused on cancel with the served line, the row then SERVED" do
    order = order!(@player, catalog_card_seasons(:common_card_one), 300)
    sign_in_through_the_site(@player)
    visit market_my_orders_path(locale: :en)
    assert_selector "section[aria-labelledby=my-orders-in-progress-heading] .market-row", text: "Tin Soldier"

    served_by_ada!(order, catalog_card_seasons(:common_card_one))
    find("button[aria-label='Cancel the order, Tin Soldier']").click
    within("dialog#cancel-order-#{order.token}") { click_button "CANCEL THE ORDER" }

    assert_text "This order has just been served."
    assert_selector recent_rows, text: /Tin Soldier.*SERVED.*Sold by Ada · Common S1/m
    assert_no_selector "section[aria-labelledby=my-orders-in-progress-heading]"
    assert_selector available(700)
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

  test "a listing above an order shows under MY ORDERS and in the bell, and the bell tells of the order served" do
    rare = catalog_card_seasons(:rare_card_one)
    order = order!(@player, rare, 100)
    Game::Market::RebuildWanted.new.call(player: @player).value!
    lister = accounts_players(:administrator).tap { it.update!(persona_name: "Eve") }
    fund!(lister, 1_000)
    hold(lister, rare.id, 1)
    listing = Game::Market::ListCard.new.call(player: lister, card_season_id: rare.id, starting_price: 150,
      duration_hours: 24, settings_token: Game::Market::CurrentSettings.call.token).value!
    sign_in_through_the_site(@player)

    visit market_my_orders_path(locale: :en)

    assert_selector ".market-row__note", text: /Eve is selling Blue Depths for\s+150\s*, above your order\./
    assert_selector ".market-row__note a.button--link[href='#{market_listing_path(locale: :en, token: listing.token)}']", text: "SEE THE LISTING"
    open_bell
    within("#bell-panel") { assert_selector ".bell__line", text: /Blue Depths is on sale for\s+150\s*, above your order\./ }

    served_by_ada!(order, rare)
    visit market_my_orders_path(locale: :en)
    open_bell

    within("#bell-panel") do
      assert_selector ".bell__line", text: /Your order on Blue Depths was filled: the card joins your collection\./
      assert_no_selector ".bell__line", text: /above your order/
    end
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

  test "a card published only below Rare offers no order from its detail, and its order screen says why with no form" do
    sign_in_through_the_site(@player)

    visit card_path(locale: :en, slug: "tin-soldier")
    assert_selector ".card-detail h1", text: "Tin Soldier"
    assert_no_selector ".card-detail .button", text: /place an order/i

    visit new_market_card_order_path(locale: :en, slug: "tin-soldier")
    assert_selector ".order-form__lead", text: "Tin Soldier exists only below Rare, and the market sells Rare cards and above: no buy order can reach it."
    assert_no_field "order-price"
    assert_no_selector ".order-form__submit"
  end

  test "a visitor sees MY ORDERS greyed and is led to the landing from the form" do
    visit market_path(locale: :en)
    assert_selector ".market-screen__chips .tabs__tab--disabled", text: "MY ORDERS"

    visit new_market_card_order_path(locale: :en, slug: "blue-depths")
    assert_current_path home_path(locale: :en)
  end
end
