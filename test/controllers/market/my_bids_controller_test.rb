require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_bidding"
require_relative "../../support/market_row_pages"

class Market::MyBidsControllerTest < ActionDispatch::IntegrationTest
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketRowPages
  include MarketSettings
  include SteamSignIn

  setup do
    @seller = accounts_players(:player)
    @bidder = accounts_players(:moderator)
    @rival = accounts_players(:administrator)
    @common = catalog_card_seasons(:common_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    open_market!(first_opened_at: 1.day.ago)
    [ @bidder, @rival ].each { fund!(it, 300_000) }
  end

  def bids(locale: :en, **params) = get(market_my_bids_path(locale:, **params))

  test "a visitor is refused with sign_in_required" do
    get market_my_bids_path(locale: :en, format: :json)

    assert_response :unauthorized
    assert_equal "sign_in_required", response.parsed_body.dig("error", "code")
  end

  test "a player who never bid sees the empty line and the way on, in both languages" do
    sign_in(@bidder)

    bids
    assert_response :success
    assert_select "title", "My bids"
    assert_select "turbo-frame#market-tab[target=_top] section.market-screen[data-title=?]", "My bids"
    assert_select "h1", "Market"
    assert_select ".market-empty__title", "No bid in progress"
    assert_select ".market-screen__empty", "A bid only binds you if you win."
    assert_select ".market-screen__empty-state a.button--link[href=?]", market_path(locale: :en)

    bids(locale: :fr)
    assert_select ".market-empty__title", "Aucune enchère en cours"
  end

  test "three auctions each appear once with their status word, price, own maximum and group" do
    leading = listing!(seller: @seller, card_season: @common, starting_price: 20_000)
    outbid = listing!(seller: @seller, card_season: @rare, starting_price: 20_000, hours: 30)
    ended = listing!(seller: @seller, card_season: @uncommon, status: "unsold", ends_at: 1.day.ago)
    assert bid(@bidder, 30_000, leading).success?
    assert bid(@rival, 90_000, outbid).success?
    assert bid(@bidder, 40_000, outbid).success?
    Game::Market::Bid.create!(listing: ended, player: @bidder, maximum: 25_000, price_after: 1_300, outcome: "lost")
    sign_in(@bidder)

    bids

    assert_select "section[aria-labelledby=my-bids-in-progress-heading] .market-row", 2
    assert_select "section[aria-labelledby=my-bids-recent-heading] .market-row", 1
    assert_select "#my-bids-recent-heading", "FINISHED RECENTLY"
    assert_select ".market-row__chip", text: "LEADING"
    assert_select ".market-row__chip", text: "OUTBID"
    assert_select ".market-row__chip", text: "LOST"
    assert_select "[data-row-token=?]", leading.token, 1
    assert_select ".market-row__fact dt", text: "My maximum", count: 3
    assert_select ".market-row__fact dd .picoin-amount[aria-label=?]", "30,000 PiCoins"
    assert_select ".market-row__fact dd .picoin-amount[aria-label=?]", "40,000 PiCoins"
    assert_select ".tabs__tab--current[aria-current=page]", /\AMY BIDS/
    assert_no_match(/90,000|90000/, response.body)
  end

  test "a row is one link to its auction, an outbid one opening on the maximum field, and no row carries a RELEVER button" do
    leading = listing!(seller: @seller, card_season: @common, starting_price: 20_000)
    outbid = listing!(seller: @seller, card_season: @rare, starting_price: 20_000, hours: 30)
    ended = listing!(seller: @seller, card_season: @uncommon, status: "unsold", ends_at: 1.day.ago)
    assert bid(@bidder, 30_000, leading).success?
    assert bid(@rival, 90_000, outbid).success?
    assert bid(@bidder, 40_000, outbid).success?
    Game::Market::Bid.create!(listing: ended, player: @bidder, maximum: 25_000, price_after: 1_300, outcome: "lost")
    sign_in(@bidder)

    bids

    assert_select "a.market-row__title[href=?]", market_listing_path(locale: :en, token: outbid.token, focus: "maximum"), "Blue Depths"
    assert_select "a.market-row__title[href=?]", market_listing_path(locale: :en, token: leading.token), "Tin Soldier"
    assert_select "a.market-row__title[href=?]", market_listing_path(locale: :en, token: ended.token)
    assert_select ".market-row__action", false
  end

  test "a row reads in French" do
    outbid = listing!(seller: @seller, card_season: @rare, starting_price: 20_000)
    assert bid(@rival, 90_000, outbid).success?
    assert bid(@bidder, 40_000, outbid).success?
    sign_in(@bidder)

    bids(locale: :fr)

    assert_select ".market-row__chip", text: "DÉPASSÉ"
    assert_select ".market-row__fact dt", text: "Mon maximum"
  end

  test "a due open row says the close is under way and has no action" do
    due = listing!(seller: @seller, card_season: @rare, ends_at: 1.minute.ago)
    Game::Market::Bid.create!(listing: due, player: @bidder, maximum: 25_000, price_after: 1_300, outcome: "beaten")
    sign_in(@bidder)

    bids

    assert_select ".market-row__fact dd", text: "Closing…"
    assert_select ".market-row__action", false
  end

  test "the chips on the market screen include MES ENCHÈRES, greyed for a visitor and a link for a player" do
    get market_path(locale: :en)
    assert_select "span.tabs__tab--disabled[aria-disabled=true]", "MY BIDS"

    sign_in(@bidder)
    get market_path(locale: :en)
    assert_select "a.tabs__tab[href=?]", market_my_bids_path(locale: :en), "MY BIDS"
    assert_equal %w[LISTINGS MY\ BIDS MY\ SALES MY\ ORDERS SOUGHT], css_select(".market-screen__chips .tabs__tab").map { it.text.strip }
  end

  test "a GET writes nothing, and no database id, leader maximum or style attribute is in the page" do
    listing = listing!(seller: @seller, card_season: @common, starting_price: 20_000)
    assert bid(@rival, 77_777, listing).success?
    assert bid(@bidder, 30_000, listing).success?
    sign_in(@bidder)

    assert_no_difference [ -> { Game::Market::Bid.count }, -> { Game::Market::LedgerEntry.count } ] do
      bids
    end

    assert_select "[style]", false
    assert_no_match(/(?:id|listing)[-_=:"]#{listing.id}\b/, response.body)
    assert_no_match(/77,777|77777/, response.body)
  end

  test "a suspended market draws the banner and an outbid row opens its auction without the maximum field" do
    outbid = listing!(seller: @seller, card_season: @rare, starting_price: 20_000)
    assert bid(@rival, 90_000, outbid).success?
    assert bid(@bidder, 40_000, outbid).success?
    close_market!(first_opened_at: 1.day.ago)
    sign_in(@bidder)

    bids

    assert_select "#market-suspended-banner", 1
    assert_select ".market-row__title[data-row-token=?][href=?]", outbid.token, market_listing_path(locale: :en, token: outbid.token)
  end

  def row_tokens(selector) = css_select("#{selector} [data-row-token]").map { it["data-row-token"] }

  def bid_on!(listing, outcome) = Game::Market::Bid.create!(listing:, player: @bidder, maximum: 25_000, price_after: 1_300, outcome:)

  test "bids arrive a page at a time, the summary counting every outbid one, the finished group opening under its own heading" do
    open = Array.new(3) { |index| listing!(seller: @seller, card_season: @common, hours: index + 1).tap { bid_on!(it, "outbid") } }
    ended = [ 1, 2 ].map { listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: it.hours.ago).tap { bid_on!(it, "lost") } }
    sign_in(@bidder)

    with_row_page_size(2) do
      bids
      assert_select ".market-summary__lead", "3 outbid offers."
      assert_equal open.first(2).map(&:token), row_tokens("#my-bids-in-progress-rows")
      assert_select "#my-bids-recent-heading", false
      assert_select "#my-bids-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]", market_my_bids_path(locale: :en, page: 2), "Load more"
      assert_select "[data-controller~=next-page][data-action~='focusout->next-page#focusLeft']"

      get market_my_bids_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      assert_equal Mime[:turbo_stream], response.media_type
      assert_equal [ open.last.token ], row_tokens("turbo-stream[action=append][target=my-bids-in-progress-rows]")
      assert_select "turbo-stream[action=before][target=my-bids-pages] #my-bids-recent-heading", "FINISHED RECENTLY"
      assert_equal [ ended.first.token ], row_tokens("turbo-stream[action=before][target=my-bids-pages] #my-bids-recent-rows")
      assert_select ".market-summary", false
      assert_select "turbo-stream[action=replace][target=my-bids-pages] a[rel=next][href=?]", market_my_bids_path(locale: :en, page: 3)

      get market_my_bids_path(locale: :en, page: 3), headers: ROW_PAGE_STREAM
      assert_equal [ ended.last.token ], row_tokens("turbo-stream[action=append][target=my-bids-recent-rows]")
      assert_select "turbo-stream[action=before]", false
      assert_no_match(/rel="next"/, response.body)

      get market_my_bids_path(locale: :en, page: 99), headers: ROW_PAGE_STREAM
      assert_response :success
      assert_equal [ ended.last.token ], row_tokens("turbo-stream[action=append][target=my-bids-recent-rows]")

      bids(page: "nonsense")
      assert_response :success
      assert_equal open.first(2).map(&:token), row_tokens("#my-bids-in-progress-rows")
    end
  end

  test "a player with bids in progress only reads the empty finished group on the last page" do
    open = Array.new(3) { |index| listing!(seller: @seller, card_season: @common, hours: index + 1).tap { bid_on!(it, "outbid") } }
    sign_in(@bidder)

    with_row_page_size(2) do
      bids
      assert_select "#my-bids-recent-heading", false

      get market_my_bids_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      assert_equal [ open.last.token ], row_tokens("turbo-stream[action=append][target=my-bids-in-progress-rows]")
      assert_select "turbo-stream[action=before][target=my-bids-pages] .market-rows__empty", "No bid finished recently."
    end
  end

  test "auctions ending at the same moment keep one order from page to page" do
    ends_at = 3.hours.from_now
    open = Array.new(3) { listing!(seller: @seller, card_season: @common, ends_at:).tap { bid_on!(it, "outbid") } }
    sign_in(@bidder)

    with_row_page_size(2) do
      bids
      shown = row_tokens("#my-bids-in-progress-rows")
      get market_my_bids_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      shown += row_tokens("turbo-stream[action=append][target=my-bids-in-progress-rows]")
      assert_equal open.map(&:token).sort, shown
    end
  end
end
