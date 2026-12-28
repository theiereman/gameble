require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/market"
require_relative "../../support/market_auctions"
require_relative "../../support/counting_rate_limit"
require_relative "../../support/market_listings"
require_relative "../../support/market_orders"
require_relative "../../support/market_row_pages"
require_relative "../../support/custom_sets"
require_relative "../../support/game_sets"
require_relative "../../support/singleton_stub"
require_relative "../../support/archive_at_reference"
require_relative "../../../app/domains/market/test/support/market_archive"
require_relative "../../../app/domains/market/test/support/market_signals"
require_relative "../../../app/domains/market/test/support/market_wallets"

class Market::OrdersControllerTest < ActionDispatch::IntegrationTest
  include MarketArchive
  include MarketSignals
  include ArchiveAtReference
  include CountingRateLimit
  include CustomSets
  include GameSets
  include MarketListings
  include MarketOrders
  include MarketRowPages
  include MarketAuctions
  include MarketSettings
  include SingletonStub
  include SteamSignIn
  include MarketWallets

  setup do
    @player = accounts_players(:player)
    @settings = open_market!(first_opened_at: 1.day.ago)
    fund!(@player, 1_000)
  end

  def place(price: "100", locale: :en, settings_token: @settings.token)
    post market_card_orders_path(locale:, slug: "blue-depths"), params: { price:, settings_token: }
  end

  test "a visitor is sent to the landing from the form and from the post" do
    get new_market_card_order_path(locale: :en, slug: "blue-depths")
    assert_redirected_to home_path(locale: :en)

    assert_no_difference(-> { order_count }) { place }
    assert_redirected_to home_path(locale: :en)
  end

  test "the form draws the card, the field empty, the lowest minimum and the order's duration, and no rarity chip or balance line" do
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: "blue-depths")

    assert_response :success
    assert_select "h1", "Blue Depths"
    assert_select "#order-price[value='']"
    assert_select "#order-lowest", "At least 78, the Rare minimum"
    assert_select ".order-form__side > .order-form__card .card"
    assert_select "#order-form[action=?][method=post]", market_card_orders_path(locale: :en, slug: "blue-depths")
    assert_select "input[name=settings_token][value=?]", @settings.token
    assert_select ".order-form__fact dd", text: "7 days"
    assert_select ".order-reach__chip", 0
    assert_not_includes response.body, "never bids for you"
    assert_no_match(/\b#{@player.id}\b.*order/, response.body.scan(/data-[\w-]+="[^"]*"/).join(" "))
  end

  test "the form lists the card's edition with its minimum, saying nothing of a price not typed yet, in both languages" do
    sign_in(@player)

    get new_market_card_order_path(locale: :fr, slug: "blue-depths")

    assert_select "#order-lowest", "Au moins 78, le minimum d'une Rare"
    assert_select "#order-editions-label", "Éditions que votre ordre peut acheter"
    assert_select ".order-editions__name", "Rare · S1"
    assert_select ".order-editions__row", /minimum 78/
    assert_select "[data-order-form-target=reached][hidden]"
    assert_select "[data-order-form-target=missed][hidden]"
  end

  test "each edition says whether the price of the form can buy it" do
    sign_in(@player)

    place(price: "77")
    assert_select "[data-order-form-target=missed]:not([hidden])", "price too low"
    assert_select "[data-order-form-target=reached][hidden]"

    place(price: "100")
    open_form
    assert_select "[data-order-form-target=reached]:not([hidden])", "included"
    assert_select "[data-order-form-target=missed][hidden]"
  end

  test "an unknown card is a 404" do
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: "no-such-game")

    assert_response :not_found
  end

  test "a placed order leads to MES ORDRES with the order named in the flash" do
    sign_in(@player)

    assert_difference(-> { order_count }) { place }

    order = latest_order
    assert_redirected_to market_my_orders_path(locale: :en)
    assert_equal order.token, flash[:placed_order]
    assert_not_includes response.location, order.id.to_s
  end

  test "a refusal keeps the typed value, marks the field invalid and redraws the settings" do
    sign_in(@player)

    place(price: "1,001")

    assert_response :unprocessable_content
    assert_select "#order-price[value=?][aria-invalid=true]", "1,001"
    assert_select "#order-error[tabindex='-1'][autofocus]", "You can commit at most 1,000."
  end

  test "a price under the lowest sold rarity's minimum names that rarity, in both languages" do
    sign_in(@player)

    assert_no_difference(-> { order_count }) { place(price: "77") }
    assert_select "#order-error", "At least 78 for a Rare."

    place(price: "77", locale: :fr)
    assert_select "#order-error", "Au moins 78 pour une Rare."
  end

  test "a card published only as an epic asks for the epic minimum in the form and in the refusal" do
    sign_in(@player)
    epic = ActiveSupport::NumberHelper.number_to_delimited(@settings.minimum_price_epic)

    get new_market_card_order_path(locale: :en, slug: "portal")
    assert_select "#order-lowest", "At least #{epic}, the Epic minimum"

    post market_card_orders_path(locale: :fr, slug: "portal"), params: { price: (@settings.minimum_price_epic - 1).to_s, settings_token: @settings.token }
    assert_select "#order-error", "Au moins #{epic} pour une Épique."
  end

  test "a card published only below Rare draws one line saying no order reaches it and no form, in both languages" do
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: "tin-soldier")

    assert_response :success
    assert_select "h1", "Tin Soldier"
    assert_select ".order-form__lead", "Tin Soldier exists only below Rare, and the market sells Rare cards and above: no buy order can reach it."
    assert_select "#order-form", 0
    assert_select "#order-price", 0
    assert_select ".order-form__panel button", 0

    get new_market_card_order_path(locale: :fr, slug: "green-hills")
    assert_select ".order-form__lead", "Collines vertes n'existe qu'en dessous de Rare, et le marché vend les cartes Rares et plus\u202F: aucun ordre d'achat ne peut l'atteindre."
    assert_select "#order-form", 0
  end

  test "an order posted on a card published only below Rare is refused whatever its price, holds nothing and redraws the line" do
    sign_in(@player)

    assert_no_difference([ -> { order_count }, -> { ledger_entry_count } ]) do
      post market_card_orders_path(locale: :en, slug: "tin-soldier"), params: { price: "900", settings_token: @settings.token }
    end

    assert_response :unprocessable_content
    assert_select ".order-form__lead", /no buy order can reach it/
    assert_select "#order-form", 0
    assert_equal 1_000, Game::Market::Balance.call(@player).available
  end

  test "an order still running on a card published only below Rare keeps its cancel beside the line, and no form to reprice it" do
    order = order!(@player, catalog_card_seasons(:common_card_one), 100)
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: "tin-soldier")

    assert_select ".order-form__lead", /no buy order can reach it/
    assert_select "#order-form", 0
    assert_select ".order-form__panel button[data-dialog-opener-dialog-value=?][aria-label=?]", "cancel-order-#{order.token}", "Cancel the order, Tin Soldier", "CANCEL"
    assert_select "dialog#cancel-order-#{order.token} form[action=?]", market_order_cancellation_path(locale: :en, token: order.token)
  end

  def open_form(from: nil, locale: :en) = get new_market_card_order_path(locale:, slug: "blue-depths", from:)

  test "a running order draws the form prefilled with its price, posting a reprice, with its cancel beside and no MY ORDERS link" do
    sign_in(@player)
    place(price: "100")
    order = latest_order

    open_form(from: "my_orders")

    assert_response :success
    assert_select "#order-form[action=?] input[name=_method][value=patch]", market_order_path(locale: :en, token: order.token)
    assert_select "#order-form input[type=hidden][name=slug][value=blue-depths]"
    assert_select "#order-price[value='100']"
    assert_select "button.order-form__submit", /UPDATE THE ORDER/
    assert_select "#order-form button[data-dialog-opener-dialog-value=?]", "cancel-order-#{order.token}", "CANCEL"
    assert_select "dialog#cancel-order-#{order.token} form[action=?]", market_order_cancellation_path(locale: :en, token: order.token)
    assert_select "#order-form-yours ~ a[href=?]", market_my_orders_path(locale: :en), 0
  end

  test "a second order on the card is refused in the field, the form now repricing the running order" do
    sign_in(@player)
    place(price: "100")

    assert_no_difference(-> { ledger_entry_count }) { place(price: "200") }

    assert_response :unprocessable_content
    assert_select "#order-error[tabindex='-1'][autofocus]", "You already have an order on Blue Depths: 100, 7 d left."
    assert_select "#order-price[value='200']"
    assert_select "#order-form input[name=_method][value=patch]"
  end

  def reprice(order, price:, **params)
    patch market_order_path(locale: :en, token: order.token), params: { price:, slug: "blue-depths", settings_token: @settings.token, **params }
  end

  test "a reprice moves the held amount and returns to the order screen with its origin and a flash line" do
    sign_in(@player)
    place(price: "100")
    order = latest_order

    reprice(order, price: "150", from: "my_orders")

    assert_redirected_to new_market_card_order_path(locale: :en, slug: "blue-depths", from: "my_orders")
    assert_equal "Order on Blue Depths updated: 150 PiCoins held.", flash[:notice]
    assert_equal "cancelled", order.reload.status
    assert_equal 150, open_order.price
    follow_redirect!
    assert_select "#order-price[value='150']"
  end

  test "a reprice keeps the goal chain on its way back" do
    sign_in(@player)
    place(price: "100")

    reprice(latest_order, price: "120", goal: "1", of: "3")

    assert_redirected_to new_market_card_order_path(locale: :en, slug: "blue-depths", goal: "1", of: "3")
  end

  test "a reprice the balance does not cover is refused in the field and moves nothing" do
    sign_in(@player)
    place(price: "100")
    order = latest_order

    assert_no_difference(-> { ledger_entry_count }) { reprice(order, price: "1,200") }

    assert_response :unprocessable_content
    assert_select "#order-error[autofocus]", "You can commit at most 900 more."
    assert_select "#order-price[value=?]", "1,200"
    assert_equal [ "open", 100 ], order.reload.attributes.values_at("status", "price")
  end

  test "a reprice of an order no longer open redraws the form as a new order" do
    sign_in(@player)
    place(price: "100")
    order = latest_order
    Game::Market::CancelOrder.new.call(player: @player, order_id: order.id).value!

    reprice(order, price: "150")

    assert_response :unprocessable_content
    assert_select "#order-error", "This order is no longer in progress."
    assert_select "#order-form[action=?]", market_card_orders_path(locale: :en, slug: "blue-depths")
    assert_select "#order-form input[name=_method]", 0
  end

  test "a reprice posted under another card's slug is a 404 and moves nothing" do
    sign_in(@player)
    place(price: "100")
    order = latest_order

    assert_no_difference(-> { ledger_entry_count }) { reprice(order, price: "150", slug: "portal") }

    assert_response :not_found
    assert_equal [ "open", 100 ], order.reload.attributes.values_at("status", "price")
  end

  test "a visitor cannot reprice and an unknown token is a 404" do
    patch market_order_path(locale: :en, token: "nope"), params: { price: "10", slug: "blue-depths" }
    assert_redirected_to home_path(locale: :en)

    sign_in(@player)
    patch market_order_path(locale: :en, token: "nope"), params: { price: "10", slug: "blue-depths" }
    assert_response :not_found
  end

  test "an order refused as already open while none is open any more redraws the form with the retry line" do
    sign_in(@player)

    with_open_order_conflict do
      assert_no_difference(-> { ledger_entry_count }) { place(price: "200") }
    end

    assert_response :unprocessable_content
    assert_select "#order-running", 0
    assert_select "#order-error", "The Archives are busy right now. Try again in a moment."
  end

  test "the open listings of the game are drawn, the soonest to end first, each linked to its listing by token" do
    seller = accounts_players(:moderator).tap { it.update!(persona_name: "Ada") }
    later = listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), current_price: 40, hours: 24)
    sooner = listing!(seller: accounts_players(:administrator).tap { it.update!(persona_name: "Bob") },
      card_season: catalog_card_seasons(:rare_card_one), current_price: 1_200, hours: 2)
    sign_in(@player)

    open_form

    assert_select "#order-form-available", "AVAILABLE NOW"
    assert_select ".order-listing", 2
    assert_select ".order-listing:first-child .order-listing__edition", "Rare · S1"
    assert_select ".order-listing:first-child .order-listing__seller", "Sold by Bob"
    assert_select ".order-listing:first-child .order-listing__price", "1,200"
    assert_select ".order-listing:first-child a.button--link[href=?][aria-label=?]", market_listing_path(locale: :en, token: sooner.token),
      "See the listing, Rare season 1, sold by Bob, 1,200 PiCoins", "SEE THE LISTING"
    assert_select ".order-listing:last-child a[href=?]", market_listing_path(locale: :en, token: later.token)
    assert_select ".order-listing", text: /0 offers/
    assert_select "#order-price"
  end

  test "with no listing one line says nobody is selling the card, in both languages" do
    sign_in(@player)

    open_form
    assert_select ".order-listing", 0
    assert_select ".empty-state__line", "Nobody is selling Blue Depths right now. A player who has one will see your price when selling or entrusting it."

    open_form(locale: :fr)
    assert_select ".empty-state__line", "Personne ne vend Profondeurs bleues pour le moment. Un joueur qui en a un verra votre prix en le vendant ou en le confiant."
  end

  test "a goal missing the card heads the form with its bookmark" do
    Game::AddGoal.new.call(player: @player, custom_set: create_custom_set(@player, name: "Wishlist").token).value!
    sign_in(@player)

    open_form

    assert_select ".order-form__goal .goal-bookmark[aria-hidden=true]", "1"
    assert_select ".order-form__goal span:not(.goal-bookmark):not(.goal-bookmark__shape)", "You are missing this card for Wishlist"
  end

  test "no goal head when the card is in no goal" do
    sign_in(@player)

    open_form

    assert_select ".order-form__goal", 0
  end

  test "the best current order is another player's price standing over an hour, never a tied account's, and shows no name" do
    other = buyer!.tap { fund!(it, 1_000) }
    tied = buyer!.tap { fund!(it, 1_000) }.tap { it.update!(persona_name: "Twin") }
    low, high = [ @player, tied ].sort_by(&:id)
    tie_accounts!(low, high, "one_way_trades")
    order!(other, catalog_card_seasons(:rare_card_one), 80, created_at: 2.hours.ago)
    order!(tied, catalog_card_seasons(:rare_card_one), 120, created_at: 2.hours.ago)
    sign_in(@player)

    open_form

    assert_select ".order-form__best", "80"
    assert_not_includes response.body, "Twin"
    assert_not_includes response.body, tied.token
    assert_not_includes response.body, other.token
  end

  test "with no visible order the best current order is a dash, read as none" do
    order!(buyer!.tap { fund!(it, 1_000) }, catalog_card_seasons(:rare_card_one), 80, created_at: 30.minutes.ago)
    sign_in(@player)

    open_form

    assert_select ".order-form__best span[aria-hidden=true]", "—"
    assert_select ".order-form__best .visually-hidden", "none"
  end

  test "the phone back names the screen the form was opened from and the form keeps it" do
    sign_in(@player)

    open_form(from: "my_orders")
    assert_select "a.top-bar__phone-back[href=?]", market_my_orders_path(locale: :en), "My orders"
    assert_select "input[type=hidden][name=from][value=my_orders]"

    open_form(from: "card")
    assert_select "a.top-bar__phone-back[href=?][data-controller=history-back]", card_path(locale: :en, slug: "blue-depths"), "Card"

    open_form
    assert_select "a.top-bar__phone-back[href=?]", market_path(locale: :en), "Market"
    assert_select "input[name=from]", 0

    open_form(from: "elsewhere")
    assert_select "a.top-bar__phone-back[href=?]", market_path(locale: :en), "Market"

    post market_card_orders_path(locale: :en, slug: "blue-depths"), params: { price: "5", settings_token: @settings.token, from: "my_orders" }
    assert_select "a.top-bar__phone-back[href=?]", market_my_orders_path(locale: :en), "My orders"
  end

  test "a stale version redraws the form with the version in force" do
    sign_in(@player)
    newer = open_market!(first_opened_at: 1.day.ago)

    place(settings_token: @settings.token)

    assert_response :unprocessable_content
    assert_select "input[name=settings_token][value=?]", newer.token
  end

  test "a suspended market draws the banner and a disabled button" do
    close_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    get new_market_card_order_path(locale: :en, slug: "blue-depths")

    assert_select "#market-suspended-banner"
    assert_select "button.order-form__submit[disabled]"
  end

  test "a market suspended at the press draws the closed line under the disabled button, focused" do
    sign_in(@player)
    close_market!(first_opened_at: 1.day.ago)

    assert_no_difference(-> { order_count }) { place }

    assert_response :unprocessable_content
    assert_select "#market-suspended-banner"
    assert_select ".order-form__keys:has(> button.order-form__submit[disabled]) + #order-closed[role=alert][tabindex='-1'][autofocus]", "The market is closed for now."
    assert_select "#order-error[hidden]"
    assert_select "#order-price:not([aria-invalid])"
  end

  test "the eleventh post of a minute is throttled" do
    sign_in(@player)

    with_counting_rate_limit(Market::OrdersController) { 11.times { place(price: "abc") } }

    assert_redirected_to new_market_card_order_path(locale: :en, slug: "blue-depths")
  end

  test "a throttled post returns to the form keeping where it was opened from and its goal chain" do
    sign_in(@player)

    with_counting_rate_limit(Market::OrdersController) do
      11.times { post market_card_orders_path(locale: :en, slug: "blue-depths"), params: { price: "abc", from: "card", goal: "1", of: "3" } }
    end

    assert_redirected_to new_market_card_order_path(locale: :en, slug: "blue-depths", from: "card", goal: "1", of: "3")
  end

  test "with no listing, the form lists the Archives' editions of the game, each opening the purchase confirmation" do
    open_market!(first_opened_at: 1.day.ago, archive_price_rare: 500)
    stock!(catalog_card_seasons(:rare_card_one))
    sign_in(@player)

    get new_market_card_order_path(locale: :fr, slug: "blue-depths")

    assert_select ".order-archive[data-archive-offer='blue-depths-1'] .order-listing__edition", /Rare · S1\s+ARCHIVES/
    assert_select ".order-archive .order-listing__facts", /prix fixe\s+500/
    assert_select ".order-archive a.button[href=?][data-turbo-frame=archive-purchase][data-action='purchase-dialog#open'][aria-label=?]",
      new_market_archive_purchase_path(locale: :fr, slug: "blue-depths", number: 1),
      "Acheter aux Archives, Profondeurs bleues Rare saison 1, 500 PiCoins", text: "ACHETER · 500"
    assert_select ".order-form[data-controller~=purchase-dialog] dialog#archive-purchase-dialog"
  end

  test "an Archive offer carries no cap line under the week's limit, then the next Monday" do
    open_market!(first_opened_at: 1.day.ago, archive_price_rare: 500)
    stock!(catalog_card_seasons(:rare_card_one))
    sign_in(@player)

    get new_market_card_order_path(locale: :fr, slug: "blue-depths")
    assert_select ".order-archive .archive-offer__cap", ""

    5.times do
      withdrawal!(@player, catalog_card_seasons(:common_card_one),
        price: 50, settings_id: Game::Market::CurrentSettings.call.id, created_at: Time.current)
    end
    get new_market_card_order_path(locale: :en, slug: "blue-depths")
    assert_select ".order-archive .archive-offer__cap", /\A5 Archive purchases a week · next on /
  end

  test "a game with an open listing shows the listing and no Archives line" do
    open_market!(first_opened_at: 1.day.ago, archive_price_rare: 500)
    stock!(catalog_card_seasons(:rare_card_one))
    listing!(seller: accounts_players(:moderator), card_season: catalog_card_seasons(:rare_card_one))
    sign_in(@player)

    get new_market_card_order_path(locale: :fr, slug: "blue-depths")

    assert_select ".order-listing", 1
    assert_select ".order-archive", 0
    assert_select "dialog#archive-purchase-dialog", 0
  end

  test "a suspended market keeps the Archives lines with ACHETER disabled" do
    close_market!(first_opened_at: 1.day.ago, archive_price_rare: 500)
    stock!(catalog_card_seasons(:rare_card_one))
    sign_in(@player)

    get new_market_card_order_path(locale: :fr, slug: "blue-depths")

    assert_select ".order-archive button.button[disabled]", "ACHETER · 500"
    assert_select "dialog#archive-purchase-dialog", 0
  end

  def chain_goal
    insert_set(%i[rare_card_one portal_one].map { catalog_card_seasons(it).id }, { complete: 2 })
    Game::AddGoal.new.call(player: @player, kind: "theme", key: "roguelike").value!
  end

  def place_in_chain(slug: "blue-depths", price: "100", goal: 1, of: 2)
    post market_card_orders_path(locale: :en, slug:), params: { price:, settings_token: @settings.token, goal:, of: }
  end

  test "an order placed from a goal's chain opens the form on its next card, the result above the heading that takes the focus" do
    chain_goal
    sign_in(@player)

    place_in_chain

    assert_redirected_to new_market_card_order_path(locale: :en, slug: "portal", goal: 1, of: 2)
    follow_redirect!
    assert_select "p#order-chain-result + h1#order-form-heading[tabindex='-1'][autofocus][aria-describedby=order-chain-result]", "Portal"
    assert_select "#order-chain-result", "Order placed on Blue Depths: 100 PiCoins held. Card 1 of 2."
    assert_select "#order-form input[type=hidden][name=goal][value='1']"
    assert_select "#order-form input[type=hidden][name=of][value='2']"
  end

  test "the chain's last order returns to the goal's album, its result a toast and the album heading focused" do
    chain_goal
    sign_in(@player)
    place

    place_in_chain(slug: "portal", price: "300")

    assert_redirected_to library_set_path(locale: :en, kind: "theme", key: "roguelike")
    assert_equal "Order placed on Portal: 300 PiCoins held. Card 2 of 2.", flash[:notice]
    follow_redirect!
    assert_select "#toasts", text: /Card 2 of 2\./
    assert_select "#set-album-heading[autofocus]"
    assert_select "#set-album-goal a", false
  end

  test "a chain's length missing or under what is left counts from the cards left" do
    chain_goal
    sign_in(@player)

    place_in_chain(of: "x")

    assert_equal "Order placed on Blue Depths: 100 PiCoins held. Card 1 of 2.", flash[:order_chain]
  end

  test "a refused order in a chain redraws the form keeping the chain" do
    chain_goal
    sign_in(@player)

    place_in_chain(price: "5")

    assert_response :unprocessable_content
    assert_select "#order-form input[name=goal][value='1'] + input[name=of][value='2']"
    assert_select "#order-chain-result", 0
    assert_select "h1#order-form-heading:not([autofocus])"
  end

  def chain_goal_of_three
    fund!(@player, 100_000)
    insert_set(%i[rare_card_one portal_one legendary_card_one].map { catalog_card_seasons(it).id }, { complete: 3 })
    Game::AddGoal.new.call(player: @player, kind: "theme", key: "roguelike").value!
  end

  def chain_path(slug, of: 3) = new_market_card_order_path(locale: :en, slug:, goal: 1, of:)

  test "in a chain, arrows on both sides of the button lead to the cards before and after, dead at either end" do
    chain_goal_of_three
    sign_in(@player)

    get chain_path("portal")
    assert_select ".order-form__keys > a.button--icon[href=?]:first-child", chain_path("blue-depths"), "Previous card"
    assert_select ".order-form__keys > a.button--icon[href=?]:last-child", chain_path("golden-crown"), "Next card"

    get chain_path("blue-depths")
    assert_select ".order-form__keys > button.button--icon[disabled]:first-child", "Previous card"
    assert_select ".order-form__keys > a.button--icon", 1

    get chain_path("golden-crown")
    assert_select ".order-form__keys > button.button--icon[disabled]:last-child", "Next card"
    assert_select ".order-form__keys > a.button--icon", 1
  end

  test "no arrows outside a chain, for a goal that is none of the player's, or on the chain's only card" do
    chain_goal
    sign_in(@player)

    open_form
    assert_select ".order-form__keys .button--icon", 0

    get new_market_card_order_path(locale: :en, slug: "blue-depths", goal: 7, of: 2)
    assert_select ".order-form__keys .button--icon", 0

    place
    get chain_path("portal", of: 1)
    assert_select ".order-form__keys .button--icon", 0
  end

  test "an order placed after passing a card over goes on to the card after it, never back to the one passed over" do
    chain_goal_of_three
    sign_in(@player)

    place_in_chain(slug: "portal", price: "300", of: 3)

    assert_redirected_to chain_path("golden-crown")
    assert_equal "Order placed on Portal: 300 PiCoins held. Card 2 of 3.", flash[:order_chain]
  end

  test "an order on the set's last card ends the chain on the album, which still offers the card passed over" do
    chain_goal
    sign_in(@player)

    place_in_chain(slug: "portal", price: "300")

    assert_redirected_to library_set_path(locale: :en, kind: "theme", key: "roguelike")
    follow_redirect!
    assert_select "#set-album-goal a[href=?]", new_market_card_order_path(locale: :en, slug: "blue-depths", goal: 1, of: 1)
  end

  test "a goal number that is none of the player's leads to MY ORDERS, as an order without a chain" do
    chain_goal
    sign_in(@player)

    place_in_chain(goal: 7)

    assert_redirected_to market_my_orders_path(locale: :en)
    assert_equal latest_order.token, flash[:placed_order]
  end

  def form_page(page) = new_market_card_order_path(locale: :en, slug: "blue-depths", page:)

  test "the open listings arrive a page at a time, the next link going back to the form even from a refused post" do
    listings = Array.new(3) do |index|
      listing!(seller: accounts_players(:moderator), card_season: catalog_card_seasons(:rare_card_one), hours: index + 1)
    end
    sign_in(@player)

    with_row_page_size(2) do
      open_form
      assert_select "#order-listings .order-listing", 2
      assert_select "#order-listing-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]", form_page(2), "Load more"
      assert_select ".order-form[data-controller~=next-page][data-action~='focusout->next-page#focusLeft']"
      assert_select ".order-archive", 0

      get form_page(2), headers: ROW_PAGE_STREAM
      assert_equal Mime[:turbo_stream], response.media_type
      assert_select "turbo-stream[action=append][target=order-listings] .order-listing", 1
      assert_select "turbo-stream[action=append][target=order-listings] a[href=?]", market_listing_path(locale: :en, token: listings.last.token)
      assert_select "turbo-stream[action=replace][target=order-listing-pages] nav[hidden]"

      get form_page(99), headers: ROW_PAGE_STREAM
      assert_response :success
      assert_select "turbo-stream[action=append][target=order-listings] .order-listing", 0

      get new_market_card_order_path(locale: :en, slug: "blue-depths", page: "nonsense")
      assert_select "#order-listings .order-listing", 2

      post market_card_orders_path(locale: :en, slug: "blue-depths"), params: { price: "1", settings_token: @settings.token },
        headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }
      assert_response :unprocessable_content
      assert_equal "text/html", response.media_type
      assert_select "#order-listing-pages a[rel=next][href=?]", form_page(2)
    end
  end
end
