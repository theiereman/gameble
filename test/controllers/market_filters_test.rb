require "test_helper"
require_relative "../support/game_sets"
require_relative "../support/market"
require_relative "../support/market_listings"

class MarketFiltersTest < ActionDispatch::IntegrationTest
  include GameSets
  include MarketListings
  include MarketSettings

  setup do
    open_market!(first_opened_at: 1.day.ago)
    seller = accounts_players(:player)
    @tin = listing!(seller:, card_season: catalog_card_seasons(:common_card_one), starting_price: 1_300, hours: 12)
    @blue = listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), starting_price: 9_000, hours: 72)
    catalog_card_seasons(:rare_card_one).update_columns(main_theme: "roguelike")
  end

  def tokens = css_select(".listing-tile").map { it.at_css("a")["href"].split("/").last }

  test "the screen draws the search, the collection's filter row whose pastilles open their sheets, every group and the two price fields" do
    get market_path(locale: :en)

    assert_response :success
    assert_select "form.market-filters[role=search][method=get][data-controller=collection-filters][data-turbo-frame=collection-results]" do
      assert_select "input[type=search][name=q]"
      assert_select ".filter-row .filter-row__pastille", 3
      assert_select ".filter-row__pastille[aria-controls=filters-rarity]", text: /Rarity/
      assert_select ".filter-row__pastille[aria-controls=filters-price]", text: /Price/
      assert_select ".filter-row__pastille[aria-controls=filters-more]", text: /More/
      assert_select "fieldset[data-group=rarity] input[name='rarity[]']", 5
      assert_select "fieldset[data-group=genre]", 0
      assert_select "input[name='season[]'], input[name=set_kind]", 0
      assert_select "fieldset[data-group=price] label", text: /Minimum price/
      assert_select "fieldset[data-group=price] label", text: /Maximum price/
      assert_select "fieldset[data-group=price] input[type=text][inputmode=numeric][data-controller=amount-field]", 2
    end
    assert_select ".filter-row__count:not([hidden])", 0
    assert_select "turbo-frame#collection-results #market-tiles"
    assert_select "[style]", false
  end

  test "the filters narrow the tiles, open the panel with their count and keep what was typed" do
    get market_path(locale: :en, rarity: [ "rare" ], min_price: "5000", max_price: "20000", q: "blue")

    assert_equal [ @blue.token ], tokens
    assert_select ".filter-row__pastille[aria-controls=filters-rarity] .filter-row__count:not([hidden])", text: /1/
    assert_select ".filter-row__pastille[aria-controls=filters-price] .filter-row__count:not([hidden])", text: /2/
    assert_select "input[name=q][value=blue]"
    assert_select "input[name='rarity[]'][value=rare][checked]"
    assert_select "input[name=min_price][value='5,000']"
    assert_select "input[name=max_price][value='20,000']"
  end

  test "price bounds grouped by thousands filter like plain ones, and a wrong grouping is no bound" do
    get market_path(locale: :en, rarity: [ "rare" ], min_price: "5,000", max_price: "20 000", q: "blue")
    assert_equal [ @blue.token ], tokens
    assert_select ".filter-row__pastille[aria-controls=filters-price] .filter-row__count:not([hidden])", text: /2/

    get market_path(locale: :en, min_price: "12,5")
    assert_select "input[name=min_price][value='']"
  end

  test "a set is searched by its name among every kind, listed once something is typed, and stays listed once chosen" do
    cards = [ catalog_card_seasons(:rare_card_one).id ]
    insert_set(cards, {}, kind: "studio", key: "deep-studio", params: { "studio" => "Deep Studio" })
    insert_set(cards, {}, kind: "franchise", key: "deep-blue", params: { "franchise" => "Deep Blue" })

    get market_path(locale: :en)
    assert_select "input[name='sets[]']", 0
    assert_select ".set-filter__status", ""

    get market_path(locale: :en, set_q: "deep")
    assert_equal %w[franchise:deep-blue studio:deep-studio], css_select("input[name='sets[]']").map { it["value"] }
    assert_select ".set-filter__status", "2 sets found"

    get market_path(locale: :en, sets: [ "studio:deep-studio" ], season: [ "2" ])
    assert_equal [ @blue.token ], tokens
    assert_select "input[name='sets[]'][checked]", 1
  end

  test "the sorts and Charger plus carry the filters" do
    25.times { listing!(seller: accounts_players(:player), card_season: catalog_card_seasons(:rare_card_one)) }

    get market_path(locale: :en, rarity: [ "rare" ], sort: "price_asc")

    assert_equal 24, tokens.size
    assert_select ".sort__option[href*='rarity%5B%5D=rare']", 4
    assert_select ".sort__option[data-turbo-frame=collection-results][data-turbo-action=advance]", 4
    assert_select "#market-pages a[rel=next][href*='rarity%5B%5D=rare'][href*='page=2'][href*='sort=price_asc']"
    assert_select "form#market-filters input[name=sort]", false
    assert_select "turbo-frame#collection-results input[type=hidden][name=sort][form=market-filters][value=price_asc]"

    get market_path(locale: :en, rarity: [ "rare" ], sort: "price_asc", page: 2), as: :turbo_stream
    assert_select "turbo-stream[action=append][target=market-tiles] .listing-tile", 2
  end

  test "a filter with no match says so, in French and English, and no filter keeps the usual line" do
    get market_path(locale: :en, rarity: [ "epic" ])
    assert_select ".market-screen__empty", "No listings match these filters."

    get market_path(locale: :fr, rarity: [ "epic" ])
    assert_select ".market-screen__empty", "Aucune annonce ne correspond à ces filtres."

    delete_listings!
    get market_path(locale: :en)
    assert_select ".market-screen__empty", "No listings for now."
  end

  test "an invalid parameter is ignored and the whole list shows" do
    get market_path(locale: :en, rarity: [ "nope" ], min_price: "abc", season: [ "x" ], sets: [ "junk" ], genre: { a: "b" })

    assert_response :success
    assert_equal [ @tin, @blue ].map(&:token), tokens
    assert_select ".filter-row__count:not([hidden])", 0
  end

  test "the screen reads in French" do
    get market_path(locale: :fr)

    assert_select "fieldset[data-group=price] legend", "Prix"
    assert_select "fieldset[data-group=price] label", text: /Prix minimum/
    assert_select "input[name=q][placeholder=?]", "Rechercher un jeu"
  end
end
