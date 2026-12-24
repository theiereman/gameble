require "test_helper"
require_relative "../support/card_window_requests"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/catalog/test/support/catalog_sets"

class CardOrderButtonTest < ActionDispatch::IntegrationTest
  include CardWindowRequests
  include Holdings
  include MarketSettings
  include SteamSignIn
  include Friendships
  include CatalogSets

  def order_buttons = css_select(".card-detail__market .button--primary")

  test "a player who holds no edition gets PLACE AN ORDER, the detail's one filled button, in the market group" do
    open_market!(first_opened_at: 1.day.ago)
    sign_in(accounts_players(:moderator))

    get_card_window card_path(locale: :en, slug: "blue-depths")

    assert_equal [ new_market_card_order_path(locale: :en, slug: "blue-depths", from: "card") ], order_buttons.map { it["href"] }
    assert_equal 1, css_select(".card-detail .button--primary").size
    assert_equal "Place an order", css_select(".card-detail__market .button").first.text.strip
  end

  test "a friend holding the card leaves PLACE AN ORDER the one filled button, the proposals secondary" do
    open_market!(first_opened_at: 1.day.ago)
    player = accounts_players(:moderator)
    friend = accounts_players(:administrator)
    make_friends(player, friend)
    hold(friend, catalog_card_seasons(:rare_card_one).id, 1)
    sign_in(player)

    get_card_window card_path(locale: :en, slug: "blue-depths")

    assert_select ".card-trade__row .button--secondary", 1
    assert_equal 1, css_select(".card-detail .button--primary").size
  end

  test "a card published only below Rare draws no order button, for a player or a visitor browsing a set" do
    open_market!(first_opened_at: 1.day.ago)
    set_id = insert_set_row!(season_id: catalog_seasons(:one).id, kind: "theme", key: "puzzle", params: { "theme" => "puzzle" })
    insert_set_memberships!([ { set_id:, card_season_id: catalog_card_seasons(:uncommon_card_one).id, position: 1 } ])

    get_card_window card_season_path(locale: :en, slug: "green-hills", number: 1, set_kind: "theme", set_key: "puzzle")
    assert_response :success
    assert_select ".card-detail__market .button", text: "Place an order", count: 0

    sign_in(accounts_players(:moderator))
    get_card_window card_path(locale: :en, slug: "tin-soldier")
    assert_response :success
    assert_empty order_buttons
    assert_select ".card-detail a[href*='/market/order/']", 0
  end

  test "a holder, a closed market and a suspended one draw no order button" do
    player = accounts_players(:moderator)
    hold(player, catalog_card_seasons(:rare_card_one).id, 1)
    sign_in(player)
    open_market!(first_opened_at: 1.day.ago)
    get_card_window card_path(locale: :en, slug: "blue-depths")
    assert_empty order_buttons

    close_market!(first_opened_at: 1.day.ago)
    get_card_window card_path(locale: :en, slug: "portal")
    assert_empty order_buttons
  end

  test "a visitor browsing a set sees the button disabled" do
    open_market!(first_opened_at: 1.day.ago)
    set_id = insert_set_row!(season_id: catalog_seasons(:one).id, kind: "theme", key: "puzzle", params: { "theme" => "puzzle" })
    insert_set_memberships!([ { set_id:, card_season_id: catalog_card_seasons(:rare_card_one).id, position: 1 } ])

    get_card_window card_season_path(locale: :en, slug: "blue-depths", number: 1, set_kind: "theme", set_key: "puzzle")

    assert_select ".card-detail__market button.button--primary[disabled]", "Place an order"
  end
end
