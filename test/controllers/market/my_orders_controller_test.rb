require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/market"
require_relative "../../support/holdings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_listings"
require_relative "../../support/market_orders"
require_relative "../../support/market_row_pages"
require_relative "../../../app/domains/market/test/support/market_notices"
require_relative "../../../app/domains/accounts/test/support/player_records"

class Market::MyOrdersControllerTest < ActionDispatch::IntegrationTest
  include MarketNotices
  include PlayerRecords
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketRowPages
  include MarketSettings
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    @settings = open_market!(first_opened_at: 1.day.ago)
    fund!(@player, 1_000)
  end

  def place(price = 100, card: catalog_cards(:rare_card))
    Game::Market::PlaceOrder.new.call(player: @player, card_id: card.id, price:, settings_token: @settings.token).value!
  end

  test "a visitor is sent to the landing" do
    get market_my_orders_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
  end

  test "a player with no order sees the one quiet line, in both languages" do
    sign_in(@player)

    get market_my_orders_path(locale: :en)
    assert_select ".empty-state__line", "You have placed no order."
    assert_select ".tabs__tab--current", "MY ORDERS"

    get market_my_orders_path(locale: :fr)
    assert_select ".empty-state__line", "Vous n'avez passé aucun ordre."
  end

  test "open orders are rows with their rarity pills, price held and a cancel named after the card, and no database id" do
    order = place(100)
    sign_in(@player)

    get market_my_orders_path(locale: :en)

    assert_select "#my-orders-in-progress-heading", "IN PROGRESS"
    assert_select ".market-row", 1
    assert_select "a.market-row__title[href=?]", new_market_card_order_path(locale: :en, slug: "blue-depths", from: "my_orders"), "Blue Depths"
    assert_select ".market-row__editions", "every Rare or better edition"
    assert_select ".market-row .order-pill", 1
    assert_select ".market-row .order-pill .visually-hidden", "Rare"
    assert_select ".market-row__chip", "IN PROGRESS"
    assert_select "button[aria-label=?]", "Cancel the order, Blue Depths"
    assert_select "form[action=?]", market_order_cancellation_path(locale: :en, token: order.token)
    assert_select ".order-result", 0
    assert_no_match(/order[\w-]*[-_\/]#{order.id}\b/, response.body)
  end

  test "an open order with a listing above its price shows who sells it, for how much, and a link to the Annonce, in both languages" do
    order = place(100)
    seller = accounts_players(:moderator)
    seller.update_columns(persona_name: "Max")
    listing = listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), starting_price: 150)
    market_notice!(player_id: @player.id, listing_id: listing.id, order_id: order.id, kind: "listed_above_order", other_player_id: seller.id,
      amount: 150)
    sign_in(@player)

    get market_my_orders_path(locale: :en)
    assert_select ".market-row__note", text: /Max is selling Blue Depths for 150.*, above your order\./m
    assert_select ".market-row__note a.button--link[href=?]", market_listing_path(locale: :en, token: listing.token), "SEE THE LISTING"

    get market_my_orders_path(locale: :fr)
    assert_select ".market-row__note", text: /Max vend Profondeurs bleues à 150.*, au-dessus de votre ordre\./m
    assert_select ".market-row__note a.button--link", "VOIR L'ANNONCE"
  end

  def ended!(card_season, status, ended_at)
    order = order!(@player, card_season, 100)
    served = { seller_id: @seller.id, served_card_season_id: card_season.id, served_at: ended_at, average_after_sale: 100 } if status == "served"
    order.update_columns(status:, updated_at: ended_at, **served.to_h)
    order
  end

  test "orders ended this week are rows under RECENTLY ENDED, the latest first, with their chip and line and no cancel" do
    @seller = create_player(persona_name: "Ada")
    open = order!(@player, catalog_card_seasons(:legendary_card_one), 100)
    ended!(catalog_card_seasons(:rare_card_one), "served", 1.hour.ago)
    ended!(catalog_card_seasons(:common_card_one), "expired", 2.days.ago)
    ended!(catalog_card_seasons(:uncommon_card_one), "cancelled", 3.hours.ago)
    ended!(catalog_card_seasons(:portal_one), "expired", 8.days.ago)
    ended!(catalog_card_seasons(:portal_one), "withdrawn", 1.hour.ago)
    sign_in(@player)

    get market_my_orders_path(locale: :en)

    assert_select "#my-orders-in-progress-heading", "IN PROGRESS"
    assert_select "section[aria-labelledby=my-orders-in-progress-heading] .market-row", 1
    assert_select "form[action=?]", market_order_cancellation_path(locale: :en, token: open.token)
    assert_select "#my-orders-recent-heading", "RECENTLY ENDED"
    recent = "section[aria-labelledby=my-orders-recent-heading]"
    assert_equal [ "Blue Depths", "Green Hills", "Tin Soldier" ], css_select("#{recent} .market-row__title").map { it.text.strip }
    assert_equal %w[SERVED CANCELLED EXPIRED], css_select("#{recent} .market-row__chip").map { it.text.strip }
    assert_select recent do
      assert_select ".market-row__chip--lime", 1
      assert_select ".market-row__chip--muted", 2
      assert_select ".market-row__note", 3
      assert_select ".market-row__note", "Sold by Ada · Rare S1"
      assert_select ".market-row__note", text: "PiCoins returned", count: 2
      assert_select "button", false
      assert_select "form", false
    end

    get market_my_orders_path(locale: :fr)

    assert_select "#my-orders-recent-heading", "TERMINÉS RÉCEMMENT"
    assert_equal %w[SERVI ANNULÉ EXPIRÉ], css_select("#{recent} .market-row__chip").map { it.text.strip }
    assert_select ".market-row__note", "Vendue par Ada · Rare S1"
    assert_select ".market-row__note", text: "PiCoins rendus", count: 2
  end

  test "orders turned into bids read from their auction: in the auction, won or outbid, each linked and none cancellable" do
    seller = accounts_players(:moderator)
    rival = accounts_players(:administrator)
    [ seller, rival ].each { fund!(it, 10_000) }
    fund!(@player, 100_000)
    cards = %i[portal_one legendary_card_one rare_card_one].map { catalog_card_seasons(it) }
    minimums = cards.to_h { [ it, @settings.minimum_price(it.rarity.to_sym) ] }
    cards.each { |card| hold(seller, card.id, 1) }
    cards.each { |card| place(minimums[card] + 10, card: card.card) }
    listings = cards.map do |card|
      Game::Market::ListCard.new.call(player: seller, card_season_id: card.id, starting_price: minimums[card], duration_hours: 24, settings_token: @settings.token).value!
    end
    listings[1].update_columns(ends_at: 1.minute.ago)
    Game::Market::CloseAuction.new.call(player: seller, listing_id: listings[1].id).value!
    Game::Market::PlaceBid.new.call(player: rival, listing_id: listings[2].id, maximum: 500).value!
    sign_in(@player)

    get market_my_orders_path(locale: :en)

    assert_equal [ "IN AUCTION" ], css_select("section[aria-labelledby=my-orders-in-progress-heading] .market-row__chip").map { it.text.strip }
    assert_equal %w[OUTBID WON], css_select("section[aria-labelledby=my-orders-recent-heading] .market-row__chip").map { it.text.strip }.sort
    listings.each { |listing| assert_select ".market-row__note a.button--link[href=?]", market_listing_path(locale: :en, token: listing.token), "SEE THE LISTING" }
    assert_select ".market-row__note", text: /The card joins your collection\./
    assert_select ".market-row__note", text: /PiCoins returned/
    assert_select ".market-row button", false
    assert_select "form[action*=cancellation]", false
    assert_no_match(/listing[\w-]*[-_\/]#{listings.first.id}\b/, response.body)

    get market_my_orders_path(locale: :fr)

    assert_select ".market-row__chip", text: "EN ENCHÈRE"
    assert_select ".market-row__chip", text: "GAGNÉE"
    assert_select ".market-row__chip", text: "DÉPASSÉE"
  end

  test "a player whose orders all ended this week sees only RECENTLY ENDED" do
    ended!(catalog_card_seasons(:common_card_one), "cancelled", 1.hour.ago)
    sign_in(@player)

    get market_my_orders_path(locale: :en)

    assert_select "#my-orders-in-progress-rows > *", false
    assert_select "#my-orders-in-progress-heading[data-row-focus-target]", false
    assert_select "#my-orders-recent-heading[data-row-focus-target=heading]", "RECENTLY ENDED"
    assert_select ".empty-state__line", text: "You have placed no order.", count: 0
  end

  test "the order just placed opens the result panel, its heading focused" do
    sign_in(@player)
    post market_card_orders_path(locale: :en, slug: "blue-depths"), params: { price: "100", settings_token: @settings.token }

    follow_redirect!

    assert_select ".order-result h2#order-result-heading[data-row-focus-target=heading]", "ORDER PLACED ON Blue Depths"
    assert_select "[data-row-focus-landing-value='']"
    assert_select ".order-result__fact dd", text: /900 available/
    assert_select ".order-result__words", text: "rares"
    assert_select ".order-result__words", text: "7 days"
  end

  test "the result panel names the rarity in French" do
    sign_in(@player)
    post market_card_orders_path(locale: :fr, slug: "blue-depths"), params: { price: "100", settings_token: @settings.token }

    follow_redirect!

    assert_select ".order-result__words", text: "rares"
  end

  def row_tokens(selector) = css_select("#{selector} [data-row-token]").map { it["data-row-token"] }

  test "orders arrive a page at a time, every one once, the in-progress ones first and the ended ones under their single heading" do
    @seller = create_player(persona_name: "Ada")
    open = %i[common_card_one uncommon_card_one rare_card_one].each_with_index.map do |name, index|
      order!(@player, catalog_card_seasons(name), 100, expires_at: (index + 1).days.from_now)
    end
    recent = [ ended!(catalog_card_seasons(:portal_one), "expired", 1.hour.ago), ended!(catalog_card_seasons(:legendary_card_one), "cancelled", 2.hours.ago) ]
    sign_in(@player)

    with_row_page_size(2) do
      get market_my_orders_path(locale: :en)
      assert_equal open.first(2).map(&:token), row_tokens("#my-orders-in-progress-rows")
      assert_select "#my-orders-in-progress-heading[data-row-focus-target=heading]", "IN PROGRESS"
      assert_select "#my-orders-recent-heading:not([data-row-focus-target])", "RECENTLY ENDED"
      assert_select "#my-orders-recent-rows > *", false
      assert_select "#my-orders-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]", market_my_orders_path(locale: :en, page: 2), "Load more"
      assert_select "[data-controller~=row-focus][data-controller~=next-page]"

      get market_my_orders_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      assert_equal Mime[:turbo_stream], response.media_type
      assert_equal [ open.last.token ], row_tokens("turbo-stream[action=append][target=my-orders-in-progress-rows]")
      assert_equal [ recent.first.token ], row_tokens("turbo-stream[action=append][target=my-orders-recent-rows]")
      assert_select "turbo-stream .market-rows__heading", false
      assert_select "turbo-stream[action=replace][target=my-orders-pages] a[rel=next][href=?]", market_my_orders_path(locale: :en, page: 3)

      get market_my_orders_path(locale: :en, page: 3), headers: ROW_PAGE_STREAM
      assert_equal [ recent.last.token ], row_tokens("turbo-stream[action=append][target=my-orders-recent-rows]")
      assert_select "turbo-stream .market-rows__heading", false
      assert_select "turbo-stream[action=replace][target=my-orders-pages] nav[hidden]"
      assert_no_match(/rel="next"/, response.body)

      get market_my_orders_path(locale: :en, page: 99), headers: ROW_PAGE_STREAM
      assert_response :success
      assert_select "turbo-stream[action=append]", false
      assert_select "turbo-stream[action=replace][target=my-orders-pages] nav[hidden]"

      get market_my_orders_path(locale: :en, page: "nonsense")
      assert_response :success
      assert_equal open.first(2).map(&:token), row_tokens("#my-orders-in-progress-rows")
    end
  end

  test "the redirect a Turbo form follows here, still asking for a stream, gets the whole screen" do
    sign_in(@player)
    post market_card_orders_path(locale: :en, slug: "blue-depths"), params: { price: "100", settings_token: @settings.token }

    get market_my_orders_path(locale: :en), headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    assert_equal "text/html", response.media_type
    assert_select "#order-result-heading", "ORDER PLACED ON Blue Depths"
  end

  test "orders that ended at the same moment keep one order from page to page" do
    @seller = create_player(persona_name: "Ada")
    at = 1.hour.ago
    tokens = %i[common_card_one uncommon_card_one rare_card_one].map { ended!(catalog_card_seasons(it), "expired", at).token }
    sign_in(@player)

    with_row_page_size(2) do
      get market_my_orders_path(locale: :en)
      shown = row_tokens("#my-orders-recent-rows")
      get market_my_orders_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      shown += row_tokens("turbo-stream[action=append][target=my-orders-recent-rows]")

      assert_equal tokens.sort.reverse, shown
    end
  end
end
