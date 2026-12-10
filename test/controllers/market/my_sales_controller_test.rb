require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_row_pages"
require_relative "../../../app/domains/market/test/support/market_records"
require_relative "../../../app/domains/market/test/support/market_auctions"

class Market::MySalesControllerTest < ActionDispatch::IntegrationTest
  include MarketRecords
  include MarketAuctions
  include Holdings
  include MarketListings
  include MarketRowPages
  include MarketSettings
  include SteamSignIn

  setup do
    @seller = accounts_players(:player)
    @common = catalog_card_seasons(:common_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    open_market!(first_opened_at: 1.day.ago)
  end

  def sales(locale: :en, **params) = get(market_my_sales_path(locale:, **params))

  test "a visitor is refused with sign_in_required" do
    get market_my_sales_path(locale: :en, format: :json)

    assert_response :unauthorized
    assert_equal "sign_in_required", response.parsed_body.dig("error", "code")
  end

  test "a seller with no listing sees the empty line and the way on" do
    sign_in(@seller)

    sales

    assert_response :success
    assert_select "title", "My sales"
    assert_select "turbo-frame#market-tab[target=_top] section.market-screen[data-title=?]", "My sales"
    assert_select "h1", "Market"
    assert_select ".market-empty__title", "Nothing for sale yet"
    assert_select ".market-screen__empty-state a.button--primary[href=?]", new_market_sale_path(locale: :en), "PUT UP FOR SALE"
    assert_select ".market-row", false
  end

  test "the empty line reads in French" do
    sign_in(@seller)

    sales(locale: :fr)

    assert_select ".market-empty__title", "Rien en vente pour l'instant"
  end

  test "rows come in two groups with status words, and the chips mark MES VENTES as current" do
    open = listing!(seller: @seller, card_season: @common, starting_price: 2_000)
    unsold = listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: 1.day.ago)
    sign_in(@seller)

    sales

    assert_select "#my-sales-in-progress-heading[tabindex='-1']", /\AIN PROGRESS\s+1\z/
    assert_select "#my-sales-ended-heading[tabindex='-1']", "FINISHED"
    assert_select "section[aria-labelledby=my-sales-in-progress-heading] .market-row", 1
    assert_select "section[aria-labelledby=my-sales-ended-heading] .market-row", 1
    assert_select ".market-row__chip", text: "IN PROGRESS"
    assert_select ".market-row__chip", text: "NO BID"
    assert_select ".market-row__title[href=?]", market_listing_path(locale: :en, token: open.token)
    assert_select ".market-row__note", /No bid, the card is returned. The stamp is not refunded./
    assert_select ".tabs__tab--current[aria-current=page]", "MY SALES"
    assert_select "a.tabs__tab[href=?]", market_path(locale: :en), "LISTINGS"
    assert_select "[data-row-token=?]", unsold.token
  end

  test "ANNULER shows only on a cancellable row, with its dialog" do
    free = listing!(seller: @seller, card_season: @common)
    led = listing!(seller: @seller, card_season: @rare)
    led.update_columns(leader_id: accounts_players(:moderator).id, leader_maximum: 30_000)
    sign_in(@seller)

    sales

    assert_select "button[aria-label=?]", "Cancel the sale, Tin Soldier", 1
    assert_select "button[aria-label=?]", "Cancel the sale, Blue Depths", 0
    assert_select "dialog#cancel-#{free.token}", 1
    assert_select "dialog#cancel-#{led.token}", 0
    assert_select "dialog#cancel-#{free.token} h2[autofocus]", "CANCEL THIS SALE?"
    assert_select "dialog#cancel-#{free.token} form[action=?]", market_listing_cancellation_path(locale: :en, token: free.token)
    assert_select "dialog#cancel-#{free.token} input[name=return_to][value=sales]"
    assert_select "dialog#cancel-#{free.token} input[name=landing][value=?]", led.token
    assert_select "dialog#cancel-#{free.token} button", text: "KEEP THE SALE"
    assert_select "dialog#cancel-#{free.token} button", text: "CANCEL THE SALE"
    assert_select "[data-dialog-opener-dialog-value=?]", "cancel-#{free.token}", 1
  end

  test "an unsold row with a free copy offers REMETTRE EN VENTE with the amounts prefilled" do
    hold(@seller, @rare.id, 1)
    listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: 1.day.ago, starting_price: 9_000)
    sign_in(@seller)

    sales

    ref = "#{@rare.card.slug}:#{@rare.season.number}"
    assert_select "a.button[href=?]", new_market_sale_path(locale: :en, ref:, start: 9_000, relisting: 1), "PUT UP FOR SALE AGAIN"
    assert_select "a.button[aria-label=?]", "Put up for sale again, Blue Depths"
  end

  test "the landing is written as a value, and absent when there is none" do
    sign_in(@seller)
    listing!(seller: @seller, card_season: @common)

    sales(landing: "ABC")
    assert_select "[data-controller~=row-focus][data-row-focus-landing-value=ABC]"

    sales(landing: "")
    assert_select "[data-controller~=row-focus][data-row-focus-landing-value='']"

    sales
    assert_select "[data-controller~=row-focus]:not([data-row-focus-landing-value])"
  end

  test "the market screen draws the chips: links for a player, greyed for a visitor" do
    get market_path(locale: :en)
    assert_select "span.tabs__tab--disabled[aria-disabled=true]", "MY SALES"
    assert_select "a[href=?]", market_my_sales_path(locale: :en), false

    sign_in(@seller)
    get market_path(locale: :en)
    assert_select "a.tabs__tab[href=?]", market_my_sales_path(locale: :en), "MY SALES"
    assert_select ".tabs__tab--current[aria-current=page]", "LISTINGS"
  end

  test "the tabs swap in place inside the market frame, under the same desk and with the trades tab lit" do
    sign_in(@seller)

    get market_path(locale: :en)
    assert_select "turbo-frame#market-tab a.tabs__tab[data-turbo-frame=market-tab][href=?]", market_my_sales_path(locale: :en)

    sales
    assert_select "turbo-frame#market-tab a.tabs__tab[data-turbo-frame=market-tab][href=?]", market_path(locale: :en), "LISTINGS"
    assert_select "turbo-frame#market-tab .market-desk"
    assert_select ".tab-bar__tab[aria-current=page][href=?]", exchanges_path(locale: :en)
    assert_select ".top-bar__phone-back", false
  end

  test "a GET writes nothing, and no database id or style attribute is in the page" do
    listing = listing!(seller: @seller, card_season: @common)
    sign_in(@seller)

    assert_no_difference [ -> { listing_count }, -> { ledger_entry_count }, -> { Game::HoldingFacts.call.count(:all) } ] do
      sales
    end

    assert_select "[style]", false
    assert_no_match(/(?:id|listing)[-_=:"]#{listing.id}\b/, response.body)
    assert_includes response.body, listing.token
  end

  test "a suspended market draws the banner, keeps ANNULER and disables REMETTRE EN VENTE" do
    hold(@seller, @rare.id, 1)
    open_listing = listing!(seller: @seller, card_season: @common)
    listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: 1.day.ago)
    close_market!(first_opened_at: 1.day.ago)
    sign_in(@seller)

    sales

    assert_select "#market-suspended-banner", 1
    assert_select "button[disabled][aria-describedby=market-suspended-banner][aria-label=?]", "Put up for sale again, Blue Depths"
    assert_select "a.button[href*=?]", "/market/sell", false
    assert_select "button[aria-label=?]:not([disabled])", "Cancel the sale, Tin Soldier"
    assert_select "dialog#cancel-#{open_listing.token}"
  end

  test "an open market draws no banner" do
    sign_in(@seller)

    sales

    assert_select "#market-suspended-banner", false
  end

  test "the summary counts the sales in progress against the seller's sale slots, a bought slot raising the limit, in both languages" do
    2.times { listing!(seller: @seller, card_season: @rare) }
    sign_in(@seller)

    sales
    assert_select ".market-summary__lead", "2 sales in progress out of 5, no bid yet."

    fund!(@seller, 500)
    Game::BuySlot.new.call(player: @seller, kind: :sale, slot: 6, settings_token: Game::Market::CurrentSettings.call.token).value!

    sales
    assert_select ".market-summary__lead", "2 sales in progress out of 6, no bid yet."

    sales(locale: :fr)
    assert_select ".market-summary__lead", "2 ventes en cours sur 6, aucune offre pour l'instant."
  end

  def row_tokens(selector) = css_select("#{selector} [data-row-token]").map { it["data-row-token"] }

  test "more sales in progress than a page send one page of rows while the summary counts them all, the empty ended group saying so from the first page" do
    open = Array.new(31) { |index| listing!(seller: @seller, card_season: @common, hours: index + 1) }
    sign_in(@seller)

    sales

    assert_select ".market-summary__lead", "31 sales in progress out of 5, no bid yet."
    assert_equal open.first(30).map(&:token), row_tokens("#my-sales-in-progress-rows")
    assert_select "#my-sales-ended-heading", "FINISHED"
    assert_select ".market-rows__empty", "No finished sale."
    assert_select "#my-sales-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]", market_my_sales_path(locale: :en, page: 2), "Load more"
    assert_select "[data-controller~=row-focus][data-controller~=next-page][data-action~='focusout->next-page#focusLeft']"
    assert_select "dialog#cancel-#{open[29].token} input[name=landing][value=?]", open[30].token

    sales(page: 2)
    assert_response :success

    get market_my_sales_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
    assert_equal Mime[:turbo_stream], response.media_type
    assert_equal [ open.last.token ], row_tokens("turbo-stream[action=append][target=my-sales-in-progress-rows]")
    assert_select "turbo-stream .market-rows__heading, turbo-stream .market-rows__empty", false
    assert_select ".market-summary", false
    assert_select "turbo-stream[action=replace][target=my-sales-pages] nav[hidden]"
    assert_no_match(/rel="next"/, response.body)
  end

  test "a page ending inside the in-progress group leaves the ended one to the next page, which starts it under its own heading" do
    open = Array.new(3) { |index| listing!(seller: @seller, card_season: @common, hours: index + 1) }
    ended = [ listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: 1.hour.ago), listing!(seller: @seller, card_season: @rare, status: "unsold", ends_at: 2.hours.ago) ]
    sign_in(@seller)

    with_row_page_size(2) do
      sales
      assert_select ".market-summary__lead", "3 sales in progress out of 5, no bid yet."
      assert_equal open.first(2).map(&:token), row_tokens("#my-sales-in-progress-rows")
      assert_select "#my-sales-ended-rows > *", false

      get market_my_sales_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
      assert_equal [ open.last.token ], row_tokens("turbo-stream[action=append][target=my-sales-in-progress-rows]")
      assert_equal [ ended.first.token ], row_tokens("turbo-stream[action=append][target=my-sales-ended-rows]")
      assert_select "turbo-stream .market-rows__heading", false
      assert_select "turbo-stream[action=replace][target=my-sales-pages] a[rel=next][href=?]", market_my_sales_path(locale: :en, page: 3)

      get market_my_sales_path(locale: :en, page: 3), headers: ROW_PAGE_STREAM
      assert_equal [ ended.last.token ], row_tokens("turbo-stream[action=append][target=my-sales-ended-rows]")
      assert_select "turbo-stream .market-rows__heading", false

      get market_my_sales_path(locale: :en, page: 99), headers: ROW_PAGE_STREAM
      assert_response :success
      assert_select "turbo-stream[action=append]", false

      sales(page: "nonsense")
      assert_response :success
      assert_equal open.first(2).map(&:token), row_tokens("#my-sales-in-progress-rows")
    end
  end

  test "a landing on a row not loaded yet is still written, the in-progress heading there for the focus to fall back on" do
    open = Array.new(3) { |index| listing!(seller: @seller, card_season: @common, hours: index + 1) }
    sign_in(@seller)

    with_row_page_size(2) do
      sales(landing: open.last.token)
    end

    assert_select "[data-row-focus-landing-value=?]", open.last.token
    assert_select "[data-row-token=?]", open.last.token, false
    assert_select "#my-sales-in-progress-heading[data-row-focus-target=heading]"
  end
end
