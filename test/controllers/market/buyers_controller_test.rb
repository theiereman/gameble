require "test_helper"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_auctions"
require_relative "../../support/market_orders"
require_relative "../../support/market_row_pages"
require_relative "../../support/second_season"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/market/test/support/market_archive"

class Market::BuyersControllerTest < ActionDispatch::IntegrationTest
  include MarketArchive
  include Holdings
  include MarketAuctions
  include MarketOrders
  include MarketRowPages
  include SecondSeason
  include MarketSettings
  include SteamSignIn

  setup do
    open_market!(first_opened_at: 1.day.ago)
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    @epic = catalog_card_seasons(:portal_one)
  end

  def want_by_goal(card_season, *players)
    wanted_by!(players, card_season)
  end

  def place(player, card_season, price)
    fund!(player, price)
    order!(player, card_season, price).tap { Game::Market::RebuildWanted.new.call(player:).value! }
  end

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  test "a visitor is sent to the landing" do
    get market_buyers_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
  end

  test "the tab lists every wanted copy, buy orders first and framed, each a link to sell that edition, and the link to the filtered sale" do
    hold(@player, @rare.id, 2)
    hold(@player, @epic.id)
    place(accounts_players(:administrator), @rare, 100)
    want_by_goal(@rare, accounts_players(:moderator))
    want_by_goal(@epic, accounts_players(:moderator))
    sign_in(@player)

    get market_buyers_path(locale: :fr)

    assert_response :success
    assert_select "title", /Recherchées/
    assert_select ".market-screen__chips .tabs__tab--current[aria-current=page]", /RECHERCHÉES\s*1/
    assert_select ".market-screen__chips .tabs__tab--current .visually-hidden", "1 avec un ordre d'achat"
    tiles = css_select(".tabs__panel .wanted-panel__tile")
    assert_equal [ new_market_card_sale_path(locale: :fr, slug: @rare.card.slug, ref: ref(@rare)),
      new_market_card_sale_path(locale: :fr, slug: @epic.card.slug, ref: ref(@epic)) ], tiles.map { it["href"] }
    assert_includes tiles.first["class"], "wanted-panel__tile--order"
    assert_not_includes tiles.last["class"], "wanted-panel__tile--order"
    assert_select tiles.first, ".wanted-panel__kind", "ORDRE D'ACHAT"
    assert_select tiles.first, ".wanted-panel__seekers", "2 joueurs la veulent"
    assert_select tiles.first, ".wanted-panel__order .picoin-amount__figure", "100"
    assert_select tiles.last, ".wanted-panel__kind", "OBJECTIF"
    assert_select tiles.last, ".wanted-panel__order", false
    assert_select tiles.first, ".listing-tile__mark--owned", "Possédée ×2"
    assert_select tiles.last, ".listing-tile__mark--owned", "Possédée ×1"
    assert_match(/, 2 joueurs la veulent, ordre d'achat 100 PiCoins, 2 exemplaires dans votre collection\. Mettre en vente\z/, tiles.first["aria-label"])
    assert_select ".wanted-panel__foot a.button--link[href=?][aria-label=?]", new_market_sale_path(locale: :fr, filter: { wanted: "1" }),
      "Tout voir, vos cartes voulues", text: "Tout voir"
    assert_no_match(/(?:data-[a-z-]+|id|name|value|href)="[^"]*\b#{@rare.id}\b/, response.body)
  end

  test "copies wanted only by goals are all listed, a Common or an Uncommon left out, and leave the chip without a badge" do
    %i[portal_one common_card_one uncommon_card_one rare_card_one legendary_card_one].each do |name|
      hold(@player, catalog_card_seasons(name).id)
      want_by_goal(catalog_card_seasons(name), accounts_players(:moderator))
    end
    sign_in(@player)

    get market_buyers_path(locale: :en)

    assert_equal %i[rare_card_one legendary_card_one portal_one].map { ref(catalog_card_seasons(it)) }, tile_refs(".tabs__panel .wanted-panel__tile")
    assert_select ".wanted-panel__filters button[name=rarity]", text: /Common|Uncommon/, count: 0
    assert_select ".market-screen__chips .market-screen__badge", false
  end

  test "the kind filter keeps the buy orders or the goals, and the rarity filter one rarity, each keeping the other" do
    hold(@player, @rare.id)
    hold(@player, @epic.id)
    place(accounts_players(:administrator), @rare, 100)
    want_by_goal(@epic, accounts_players(:moderator))
    sign_in(@player)

    get market_buyers_path(locale: :en)
    assert_select ".wanted-panel__filters button[name=kind][aria-pressed=true]", "All"
    assert_select ".wanted-panel__filters button[name=rarity]", 3
    assert_select ".wanted-panel__tile", 2

    get market_buyers_path(locale: :en, kind: "orders")
    assert_equal [ ref(@rare) ], css_select(".wanted-panel__tile").map { Rack::Utils.parse_query(URI(it["href"]).query)["ref"] }

    get market_buyers_path(locale: :en, kind: "goals")
    assert_equal [ ref(@epic) ], css_select(".wanted-panel__tile").map { Rack::Utils.parse_query(URI(it["href"]).query)["ref"] }
    assert_select "form:has(button[name=rarity]) input[type=hidden][name=kind][value=goals]"

    get market_buyers_path(locale: :en, kind: "orders", rarity: "epic")
    assert_select ".wanted-panel__tile", false
    assert_select ".empty-state", text: /None of your wanted cards matches these filters\./
    assert_select "form:has(button[name=kind]) input[type=hidden][name=rarity][value=epic]"

    get market_buyers_path(locale: :en, kind: "nonsense", rarity: "mythic")
    assert_select ".wanted-panel__tile", 2
  end

  test "the copies filter keeps the editions held twice or three times or more, the other filters keeping it" do
    hold(@player, @rare.id, 3)
    hold(@player, @epic.id, 2)
    legendary = catalog_card_seasons(:legendary_card_one)
    hold(@player, legendary.id)
    [ @rare, @epic, legendary ].each { want_by_goal(it, accounts_players(:moderator)) }
    sign_in(@player)

    get market_buyers_path(locale: :en)
    assert_select ".wanted-panel__filters button[name=copies][aria-pressed=true]", "All"
    assert_equal [ ref(@epic), ref(legendary), ref(@rare) ].sort, tile_refs.sort

    get market_buyers_path(locale: :en, copies: "2")
    assert_equal [ ref(@epic), ref(@rare) ].sort, tile_refs.sort
    assert_select "form:has(button[name=kind]) input[type=hidden][name=copies][value='2']"
    assert_select "form:has(button[name=rarity]) input[type=hidden][name=copies][value='2']"

    get market_buyers_path(locale: :en, copies: "3", rarity: "rare")
    assert_equal [ ref(@rare) ], tile_refs
    assert_select "form:has(button[name=copies]) input[type=hidden][name=rarity][value=rare]"

    get market_buyers_path(locale: :en, copies: "7")
    assert_equal 3, tile_refs.size
  end

  test "the copies filter stays hidden while every wanted edition is held once" do
    hold(@player, @epic.id)
    want_by_goal(@epic, accounts_players(:moderator))
    sign_in(@player)

    get market_buyers_path(locale: :en)

    assert_select ".wanted-panel__filters button[name=copies]", false
  end

  test "with no wanted copy the tab draws its empty line and no see-all link" do
    hold(@player, @epic.id)
    sign_in(@player)

    get market_buyers_path(locale: :fr)

    assert_select ".tabs__panel .empty-state", text: /Aucune de vos cartes n'est voulue pour le moment\./
    assert_select ".wanted-panel__tile", false
    assert_select ".wanted-panel__foot", false
    assert_select ".market-screen__chips .market-screen__badge", false
  end

  def tile_refs(selector = ".wanted-panel__tile") = css_select(selector).map { Rack::Utils.parse_query(URI(it["href"]).query)["ref"] }

  test "the list arrives a page at a time behind a next link, each next page appending its tiles once, the badge counting every buy order" do
    cards = [ @rare, @epic, catalog_card_seasons(:legendary_card_one) ]
    cards.each { hold(@player, it.id) }
    place(accounts_players(:administrator), @rare, 100)
    place(accounts_players(:administrator), @epic, 300)
    want_by_goal(cards.last, accounts_players(:moderator))
    sign_in(@player)

    with_row_page_size(1) do
      get market_buyers_path(locale: :en)
      assert_select "#wanted-tiles .wanted-panel__tile", 1
      assert_select ".market-screen__chips .tabs__tab--current .visually-hidden", "2 with a buy order"
      assert_select "#wanted-pages[data-next-page-target=pages] a.button--link[rel=next][data-turbo-stream][href=?]",
        market_buyers_path(locale: :en, page: 2), "Load more"
      assert_select "[data-controller~=next-page][data-action~='focusout->next-page#focusLeft']"
      shown = tile_refs

      get market_buyers_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      assert_equal Mime[:turbo_stream], response.media_type
      assert_select "turbo-stream[action=append][target=wanted-tiles] .wanted-panel__tile", 1
      assert_select "turbo-stream[action=replace][target=wanted-pages] a[rel=next][href=?]", market_buyers_path(locale: :en, page: 3)
      shown += tile_refs

      get market_buyers_path(locale: :en, page: 3), headers: ROW_PAGE_STREAM
      assert_select "turbo-stream[action=append][target=wanted-tiles] .wanted-panel__tile", 1
      assert_select "turbo-stream[action=replace][target=wanted-pages] nav[hidden]"
      assert_no_match(/rel="next"/, response.body)
      shown += tile_refs
      assert_equal cards.map { ref(it) }.sort, shown.sort
    end
  end

  test "the next link keeps both filters" do
    season, = publish_second_season(@player, held: [])
    hold(@player, @epic.id)
    hold(@player, Catalog::CardSeasonFacts.call.find_by!(card_id: @epic.card_id, season_id: season.id).id)
    hold(@player, @rare.id)
    want_by_goal(@epic, accounts_players(:moderator))
    want_by_goal(@rare, accounts_players(:moderator))
    sign_in(@player)

    with_row_page_size(1) do
      get market_buyers_path(locale: :en, kind: "goals", rarity: "epic")
      assert_select ".wanted-panel__tile", 1
      assert_select "#wanted-pages a[rel=next][href^='/en/market/buyers?'][href*='kind=goals'][href*='rarity=epic'][href*='page=2']"
      assert_html_fixture "wanted_pages", "[data-controller~=next-page]"

      get market_buyers_path(locale: :en, kind: "goals", rarity: "epic", page: 2), headers: ROW_PAGE_STREAM
      assert_select "turbo-stream[action=append][target=wanted-tiles] .wanted-panel__tile", 1
      assert_select "turbo-stream[action=replace][target=wanted-pages] a[rel=next]", false
    end
  end

  test "a page past the end appends nothing and a page not a number gives the first, never an error" do
    %i[portal_one legendary_card_one rare_card_one].each do |name|
      hold(@player, catalog_card_seasons(name).id)
      want_by_goal(catalog_card_seasons(name), accounts_players(:moderator))
    end
    sign_in(@player)

    with_row_page_size(2) do
      get market_buyers_path(locale: :en, page: 99), headers: ROW_PAGE_STREAM
      assert_response :success
      assert_select "turbo-stream[action=append][target=wanted-tiles] .wanted-panel__tile", 0

      get market_buyers_path(locale: :en, page: "nonsense")
      assert_response :success
      assert_select "#wanted-tiles .wanted-panel__tile", 2
      assert_select "#wanted-pages a[rel=next][href=?]", market_buyers_path(locale: :en, page: 2)
    end
  end
end
