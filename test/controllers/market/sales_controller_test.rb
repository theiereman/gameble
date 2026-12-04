require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/counting_rate_limit"
require_relative "../../support/singleton_stub"
require_relative "../../support/market_auctions"
require_relative "../../support/market_orders"

class Market::SalesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Holdings
  include MarketSettings
  include CountingRateLimit
  include SingletonStub
  include MarketAuctions
  include MarketOrders

  setup do
    number_orders_far_from_page_numbers
    @player = accounts_players(:player)
    @common = catalog_card_seasons(:common_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    Game::Market::Settings.delete_all
    @settings = open_market!
    fund(500)
  end

  def fund(amount) = Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: @player.id, amount:, settings_id: @settings.id))

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  def post_sale(card_season = @common, headers: {}, **overrides)
    post market_sales_path(locale: :en), params: { settings: @settings.token, ref: ref(card_season), starting_price: "13",
      duration_hours: "24", **overrides }, headers:
  end

  def nothing_moves(&)
    assert_no_difference([ -> { Game::Market::Listing.count }, -> { Game::Market::LedgerEntry.count }, -> { Game::Holding.sum(:reserved) } ], &)
  end

  test "the page draws one cell per edition with a free copy, and a GET writes nothing" do
    hold(@player, @rare.id, 3, reserved: 1)
    hold(@player, @common.id, 1)
    hold(@player, catalog_card_seasons(:uncommon_card_one).id, 1, reserved: 1)
    sign_in(@player)

    assert_no_difference [ -> { Game::Holding.sum(:quantity) }, -> { Game::Market::LedgerEntry.count }, -> { Game::Market::Wallet.count } ] do
      get new_market_sale_path(locale: :en)
    end

    assert_response :success
    assert_select "input[name=settings][value=?]", @settings.token
    assert_select "form#listing-form[data-controller=listing-form][data-layout=wide][data-chosen=false]"
    assert_select "[role=listbox] [role=option]", 2
    assert_select "[role=option]:first-child[data-ref=?][data-free=2][data-minimum=78][data-stamp=20][aria-selected=false][tabindex='0']", ref(@rare)
    assert_select "[role=option]:last-child[data-ref=?][data-free=1][tabindex='-1']", ref(@common)
    assert_select "[role=option]:first-child .sale-cell__minimum .picoin-amount__figure", "78"
    assert_select "[role=option]:first-child .card"
    assert_select ".sale-fields[inert]"
    assert_select "input[name=ref][value='']"
    assert_select "[style]", false
  end

  test "the form carries its fields, the three durations with the preselected one, the lines and the button" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "input[name=starting_price][inputmode=numeric][autocomplete=off][type=text]"
    assert_select "input[name=buy_now_price]", false
    assert_select "input[name=duration_hours]", 3
    assert_select "input[name=duration_hours][value=24][checked]"
    assert_select ".sale-durations__choice", text: /12 H/
    assert_select ".sale-durations__choice", text: /3 DAYS/
    assert_select ".sale-line", 3
    assert_select ".sale-line", text: /10% of the final price, at the sale/
    assert_select "button[type=submit][aria-describedby=sale-rules]", text: /PUT UP FOR SALE/
    assert_select "[role=status][aria-live=polite]"
    assert_select "form[data-turbo=false]"
  end

  test "a card's page lists only that card's editions and preselects the only one" do
    hold(@player, @rare.id, 2)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @rare.card.slug)

    assert_select "[role=option]", 1
    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@rare)
    assert_select "input[name=ref][value=?]", ref(@rare)
    assert_select "form#listing-form[data-chosen=true][data-step='2']"
    assert_select "input[name=card][value=?]", @rare.card.slug
    assert_select ".sale-fields[inert]", false
    assert_select "#sale-start-hint", "At least 78 for a rare"
  end

  test "an unknown card slug is not found" do
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: "no-such-card")

    assert_response :not_found
  end

  test "a prefill chooses the edition, fills the amounts and says they are the previous sale's" do
    hold(@player, @rare.id, 2)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@common), start: "15", relisting: "1")

    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@common)
    assert_select "input[name=starting_price][value='15']"
    assert_select ".market-sale__relisting", "These amounts are those of your previous sale."
  end

  test "an unknown ref and non-digit amounts in a prefill are ignored" do
    hold(@player, @rare.id, 2)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: "nothing:1", start: "15", relisting: "1")
    assert_select "[role=option][aria-selected=true]", false
    assert_select "input[name=starting_price][value='']"
    assert_select ".market-sale__relisting", false

    get new_market_sale_path(locale: :en, ref: ref(@common), start: "12x")
    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@common)
    assert_select "input[name=starting_price][value='']"
  end

  test "with nothing free to list the page says so and points to the capsules" do
    hold(@player, @common.id, 1, reserved: 1)
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_response :success
    assert_select ".market-sale__notice", /Aucune carte disponible à la vente\./
    assert_select ".market-sale__notice a[href=?]", booster_path(locale: :fr), "OUVRIR UNE CAPSULE"
    assert_select "form#listing-form", false
  end

  test "a visitor reads a sign-in panel with no form" do
    hold(@player, @common.id, 1)

    get new_market_sale_path(locale: :en)

    assert_response :success
    assert_select ".market-sale__notice a[href=?]", sign_in_path(locale: :en)
    assert_select "form#listing-form", false
    assert_select ".balance-chip", false
  end

  test "while the first closed version exists the form is not shown to a player with nothing to sell and the closed panel reads" do
    forget_market!
    Game::Market::CreateFirstSettings.new.call.value!
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_response :success
    assert_select ".market-sale__notice", /closed/
    assert_select "button[disabled]"
  end

  test "a suspended market shows the banner and a disabled button with a link back to the market" do
    close_market!(first_opened_at: 2.days.ago)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select "button[disabled]"
  end

  test "no database id is in the markup" do
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_no_match(/(?:data-[a-z-]+|id|name|value)="#{@rare.id}"/, response.body)
  end

  test "the page reads in French" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_select "h1", "Mettre en vente"
    assert_select "label", text: /PRIX DE DÉPART/
    assert_select ".sale-line", text: /Timbre Fiscal du Gamebler/
    assert_select ".sale-line", text: /Vendue au prix de départ, vous recevez/
    assert_select ".sale-durations__choice", text: /3 JOURS/
    assert_select ".sale-cell__free", "1 disponible"
  end

  test "a valid post lists the card, stamps the player, reserves the copy and lands on the Annonce" do
    hold(@player, @common.id, 2)
    sign_in(@player)

    assert_difference -> { Game::Market::Listing.count }, 1 do
      assert_difference -> { Game::Market::LedgerEntry.where(kind: "stamp").count }, 1 do
        post_sale(starting_price: "15", duration_hours: "72")
      end
    end

    listing = Game::Market::Listing.order(:id).last
    assert_redirected_to market_listing_path(locale: :en, token: listing.token)
    assert_response :see_other
    assert_equal [ 15, 72 ], [ listing.starting_price, listing.duration_hours ]
    assert_equal 1, Game::Holding.find_by!(player_id: @player.id, card_season_id: @common.id).reserved
    assert_equal 499, Game::Market::Balance.call(@player).available
  end

  test "a quick sale asked in JSON lists the card and answers created" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    assert_difference -> { Game::Market::Listing.count }, 1 do
      post_sale(headers: { "Accept" => "application/json" })
    end

    assert_response :created
  end

  test "a quick sale refused in JSON answers the refusal's message, its amount filled in" do
    Game::Market::Wallet.where(player_id: @player.id).update_all(available: 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78", headers: { "Accept" => "application/json" }) }

    assert_response :unprocessable_content
    assert_equal "You are short of 19 PiCoins for the stamp.", response.parsed_body.dig("error", "message")
  end

  test "a start under the minimum is refused under the field with the minimum, the typed amounts kept and nothing charged" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(starting_price: "10", duration_hours: "72") }

    assert_response :unprocessable_content
    assert_select "#sale-start-error", "At least 13 for a common."
    assert_select "input[name=starting_price][value='10'][aria-invalid=true]"
    assert_select "input[name=starting_price][aria-describedby=?]", "sale-start-hint sale-start-error"
    assert_select "input[name=duration_hours][value=72][checked]"
    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@common)
    assert_equal 500, Game::Market::Balance.call(@player).available
  end

  test "a short stamp names the shortfall, not the stamp, and links to Confier" do
    Game::Market::Wallet.where(player_id: @player.id).update_all(available: 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78") }

    assert_response :unprocessable_content
    assert_select ".sale-summary .sale-summary__short[role=alert]:not([hidden])", text: /You are short of 19 PiCoins for the stamp\./
    assert_select ".sale-summary .sale-summary__short a[href=?]", new_market_entrustment_path(locale: :en), "ENTRUST CARDS"
    assert_select "input[name=starting_price][value='78']"
  end

  test "a stamp the balance cannot pay shows in red with its shortfall before any post, the button described by it" do
    Game::Market::Wallet.where(player_id: @player.id).update_all(available: 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @rare.card.slug)

    assert_select ".sale-line--short[data-listing-summary-target=stampLine]"
    assert_select ".sale-summary__short:not([role]):not([hidden]) [data-listing-summary-target=shortText]", "You are short of 19 PiCoins for the stamp."
    assert_select ".sale-summary__submit button[type=submit][aria-describedby=?]", "sale-short sale-rules"
    assert_select "form[data-listing-form-available-value='1']"
  end

  test "an amount that is not a price is refused 422 under its field, with the values kept" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    [ "", "0", "12x", "1.5" ].each do |start|
      nothing_moves { post_sale(starting_price: start, duration_hours: "72") }

      assert_response :unprocessable_content
      assert_select "#sale-start-error", "Enter a whole number of PiCoins, above zero."
      assert_select "input[name=starting_price][aria-invalid=true]"
      assert_select "input[name=duration_hours][value=72][checked]"
    end
  end

  test "a start grouped by thousands lists the card at that amount" do
    hold(@player, @common.id, 3)
    sign_in(@player)

    [ "1,800", "1 800", "1\u00A0800" ].each { post_sale(starting_price: it, duration_hours: "72") }

    assert_equal [ 1_800 ] * 3, Game::Market::Listing.order(:id).last(3).map(&:starting_price)
  end

  test "a start grouped wrongly is refused like any other non-price, and comes back as typed" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    [ "12,5", "1,0000", "1,000 000" ].each do |start|
      nothing_moves { post_sale(starting_price: start, duration_hours: "72") }

      assert_response :unprocessable_content
      assert_select "#sale-start-error", "Enter a whole number of PiCoins, above zero."
      assert_select "input[name=starting_price][value=?]", start
    end
  end

  test "a duration outside the three is refused under the duration group with no duration checked" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(starting_price: "15", duration_hours: "5") }

    assert_response :unprocessable_content
    assert_select "fieldset[aria-describedby=sale-duration-error][aria-invalid=true]"
    assert_select "#sale-duration-error", "Choose one of the listed durations."
    assert_select "input[name=duration_hours][checked]", false
    assert_select "input[name=starting_price][value='15']"
  end

  test "a copy that is gone is refused above the grid and drops out of it" do
    hold(@player, @common.id, 1, reserved: 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@common) }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", "This card is no longer available."
    assert_select "[role=option][data-ref=?]", ref(@common), false
    assert_select "[role=option][data-ref=?]", ref(@rare)
  end

  test "an unknown ref is a copy that is gone" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(ref: "nothing:1") }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", "This card is no longer available."
  end

  test "an edition with no rarity is refused above the grid and left out of it" do
    hold(@player, @common.id, 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)
    @common.update_columns(rarity: nil)

    nothing_moves { post_sale(@common) }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", text: /no rarity yet/
    assert_select "[role=option][data-ref=?]", ref(@common), false
  end

  test "a stale version redraws the new amounts and keeps what was typed, charging nothing" do
    hold(@player, @common.id, 1)
    sign_in(@player)
    stale = @settings.token
    @settings = open_market!(minimum_price_common: 15)

    nothing_moves { post market_sales_path(locale: :en), params: { settings: stale, ref: ref(@common), starting_price: "14", duration_hours: "72" } }

    assert_response :unprocessable_content
    assert_select ".sale-summary .market-sale__refusal", text: /amounts changed/
    assert_select "input[name=settings][value=?]", @settings.token
    assert_select "[role=option][data-minimum=15]"
    assert_select "input[name=starting_price][value='14']"
    assert_select "input[name=duration_hours][value=72][checked]"
    assert_equal 500, Game::Market::Balance.call(@player).available
  end

  test "a busy market keeps what was typed" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    stub_singleton(Game::Market::Ledger, :post, ->(_entries) { raise ActiveRecord::Deadlocked }) do
      nothing_moves { post_sale(starting_price: "17") }
    end

    assert_response :unprocessable_content
    assert_select ".sale-summary .market-sale__refusal", text: /The Archives are busy/
    assert_select "input[name=starting_price][value='17']"
  end

  test "a closed market refuses the post and draws the closed panel" do
    hold(@player, @common.id, 1)
    sign_in(@player)
    @settings = close_market!(first_opened_at: 2.days.ago)

    nothing_moves { post_sale }

    assert_response :unprocessable_content
    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select ".market-sale__refusal", false
  end

  test "a visitor's post is refused with sign_in_required and writes nothing" do
    hold(@player, @common.id, 1)

    nothing_moves { post_sale }
    assert_response :see_other

    nothing_moves { post market_sales_path(locale: :en, format: :json), params: { settings: @settings.token, ref: ref(@common), starting_price: "13", duration_hours: "24" } }
    assert_response :unauthorized
    assert_equal "sign_in_required", response.parsed_body.dig("error", "code")
  end

  test "the eleventh post of a minute is throttled" do
    sign_in(@player)

    with_counting_rate_limit(Market::SalesController) { 11.times { post_sale } }

    assert_redirected_to new_market_sale_path(locale: :en)
  end

  test "the card-scoped address and a prefilled relist draw the banner with its link back while suspended" do
    close_market!(first_opened_at: 2.days.ago)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @common.card.slug)
    assert_response :success
    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select "button[disabled]"

    get new_market_sale_path(locale: :en, ref: ref(@common), start: "20", relisting: 1)
    assert_response :success
    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select "button[disabled]"
    assert_select ".market-sale__relisting"
  end

  def after_the_first_opening
    forget_market!
    @settings = open_market!(first_opened_at: 1.day.ago)
    fund(500)
  end

  test "after the first opening each cell carries its edition's price and its words, and a template per edition feeds the form" do
    after_the_first_opening
    Game::Market::EditionPrice.create!(card_season_id: @rare.id, average: 150, sales_used: 5)
    Game::Market::EditionPrice.create!(card_season_id: @common.id, average: 800, sales_used: 2)
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "[role=option][data-ref=?] .sale-cell__price .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
    assert_select "[role=option][data-ref=?] .sale-cell__price .average-price__few", ref(@common), "few sales"
    assert_select "[role=option][data-ref=?][aria-label$=?]", ref(@rare), "average price 150 PiCoins"
    assert_select "[role=option] template[data-listing-form-target=priceTemplate]", 2
    assert_select "[role=option][data-ref=?] template[data-ref=?]", ref(@rare), ref(@rare)
    assert_select ".sale-price[data-listing-fields-target=priceSlot][data-ref='']"
    assert_select ".sale-price .average-price", false
  end

  test "an edition without any sale says so, in the cell and the form" do
    after_the_first_opening
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "[role=option] .sale-cell__price .average-price--none", "No sale"
    assert_select ".sale-price[data-ref=?] .average-price--none", ref(@common)
    assert_select ".sale-price .sale-field__label", "Average price"
  end

  test "a single free edition opens chosen with its price already in the form, with its sale count" do
    after_the_first_opening
    Game::Market::EditionPrice.create!(card_season_id: @rare.id, average: 150, sales_used: 5)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select ".sale-price[data-ref=?] .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
    assert_select ".sale-price .average-price__basis", "Based on 5 sales"
  end

  test "a refused post keeps the chosen edition's price in the form" do
    after_the_first_opening
    Game::Market::EditionPrice.create!(card_season_id: @rare.id, average: 150, sales_used: 5)
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    sign_in(@player)

    post_sale(@rare, starting_price: "10")

    assert_response :unprocessable_content
    assert_select ".sale-price[data-ref=?] .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
  end

  test "no price, slot or template shows before the market's first opening" do
    Game::Market::EditionPrice.create!(card_season_id: @rare.id, average: 150, sales_used: 5)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select ".sale-cell__price", false
    assert_select ".sale-price", false
    assert_select "template[data-listing-form-target=priceTemplate]", false
    assert_select "[role=option][aria-label*=average]", false
  end

  def editions_of(card_season, count)
    numbers = (2..count + 1).to_a
    seasons = Catalog::Season.insert_all!(numbers.map { { status: :published, number: it, published_at: Time.current } }, returning: :id).rows.flatten
    rows = seasons.each_with_index.map { |season_id, index| { card_id: card_season.card_id, season_id:, prestige_score: 0.5, rating: 50, rarity: card_season.rarity, number: index + 1 } }
    Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten.each { hold(@player, it, 1) }
  end

  test "the page draws sixty cells and links the next page, which answers a stream that appends its cells" do
    hold(@player, @rare.id, 1)
    editions_of(@common, 60)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "#sale-cells > .sale-cell", 60
    assert_select "#sale-results-status", "61 editions"
    assert_select "#sale-pages[data-next-page-target=pages] a[rel=next][hidden][href*='page=2']"
    assert_select ".sale-cell .card[data-controller~=tilt]", false

    get new_market_sale_path(locale: :en, page: 2), headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=append][target=sale-cells] template .sale-cell", 1
    assert_select "turbo-stream[action=replace][target=sale-pages] template #sale-pages a[rel=next]", false
  end

  test "the filters in the query narrow the grid, and a chosen edition the filter hides stays chosen in the form" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 2)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare), filter: { query: "", doubles: "1" })

    assert_select "[role=option]", 1
    assert_select "[role=option][data-ref=?]", ref(@common)
    assert_select "#sale-search[form=sale-filter][value='']"
    assert_select "input[form=sale-filter][name='filter[doubles]'][checked]"
    assert_select "form#sale-filter[method=get][data-turbo-frame=sale-results]"
    assert_select "input[name=ref][data-listing-form-target=ref][value=?]", ref(@rare)
    assert_select "[data-listing-form-target=edition][hidden][data-ref=?][data-minimum=78]", ref(@rare)
    assert_select "#sale-start-hint", /78/
  end

  test "a filter that keeps nothing says so and offers to clear it" do
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, filter: { query: "zzzz" })

    assert_select ".sale-grid__empty", /No edition matches these filters/
    assert_select ".market-sale__notice", false
  end

  def buyer_order(price = 900, player: accounts_players(:moderator), card: @uncommon)
    fund!(player, 10_000)
    order!(player, card, price)
  end

  def post_order_sale(order, card_season = @uncommon, **overrides)
    post market_order_sale_path(locale: :en), params: { settings: @settings.token, ref: ref(card_season), order: order.token, starting_price: "",
      duration_hours: "24", **overrides }
  end

  test "the chosen copy shows the best order's banner, the listing button turning secondary, and the others carry theirs in templates" do
    hold(@player, @uncommon.id, 1)
    hold(@player, @common.id, 1)
    order = buyer_order
    sign_in(@player)

    get new_market_sale_path(locale: :en)
    assert_select ".sale-order-slot:empty"

    get new_market_sale_path(locale: :en, ref: ref(@uncommon))

    assert_select ".sale-fields .sale-order-slot[data-ref=?] .sale-order", ref(@uncommon) do
      assert_select ".sale-order__title", text: /A buy order is waiting for you: 900/
      assert_select ".sale-order__terms", text: /Instant sale, no stamp\. You receive 810\s+\(Brotherhood Effort: 90\s*\)\./
      assert_select "button.button--primary[type=submit][name=order][value=?][formaction=?][aria-label=?]", order.token, market_order_sale_path(locale: :en),
        "Sell now to the buy order, 810 PiCoins received", text: "SELL NOW"
    end
    assert_select ".sale-summary button.button--secondary[type=submit]", text: /PUT UP FOR SALE/
    assert_select "[role=option][data-ref=?][data-order='900']", ref(@uncommon)
    assert_select "[data-listing-form-target=edition][data-order='900']"
    assert_select "[role=option][data-ref=?][data-order='']", ref(@common)
    assert_select "template[data-listing-form-target=orderTemplate][data-ref=?]", ref(@common)
    assert_includes response.body, "No buy order for this card."
    assert_no_match(/(?:data-[a-z-]+|id|name|value)="#{order.id}"/, response.body)
  end

  test "without an order the no-order line takes the banner's place and the listing button stays primary" do
    hold(@player, @uncommon.id, 1)
    fund!(@player, 10_000)
    order!(@player, @uncommon, 900)
    sign_in(@player)

    get new_market_sale_path(locale: :fr, ref: ref(@uncommon))

    assert_select ".sale-order-slot .sale-order-none", "Aucun ordre d'achat pour cette carte."
    assert_select ".sale-order", false
    assert_select ".sale-summary button.button--primary[type=submit]"
  end

  test "an edition with orders says how many wait, prefills the start at the lowest, and carries every price in its cell and its template" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    order = buyer_order(900, card: @rare)
    buyer_order(700, card: @rare, player: accounts_players(:administrator))
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select ".sale-orders-slot[data-ref=?] .sale-orders", ref(@rare), text: /2 buy orders, the best at 900/
    assert_select "#sale-start[value=?]", "700"
    assert_select "[role=option][data-ref=?][data-orders=?]", ref(@rare), "900,700"
    assert_select "[role=option][data-ref=?][data-orders='']", ref(@common)
    assert_select "template[data-listing-form-target=ordersTemplate][data-ref=?] .sale-orders", ref(@rare)
    assert_select "template[data-listing-form-target=ordersTemplate][data-ref=?]", ref(@common), false
    assert_select ".sale-opening[aria-hidden=true] [data-listing-fields-target=openingLine][hidden]"
    assert_select ".sale-opening[aria-live]", false
    assert_select ".visually-hidden[role=status][aria-live=polite][data-listing-fields-target=status]"
    assert_no_match(/(?:data-[a-z-]+|id|name|value)="#{order.id}"/, response.body)

    get new_market_sale_path(locale: :fr, ref: ref(@rare), start: "850")

    assert_select ".sale-orders", text: /2 ordres d'achat, le meilleur à 900/
    assert_select "#sale-start[value=?]", "850"
  end

  test "an order placed under an older minimum prefills the start at the current minimum" do
    hold(@player, @rare.id, 1)
    buyer_order(@settings.minimum_price_rare, card: @rare)
    minimum = @settings.minimum_price_rare + 100
    open_market!(minimum_price_rare: minimum)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select "#sale-start[value=?]", minimum.to_s
    assert_select "[role=option][data-ref=?][data-minimum=?]", ref(@rare), minimum.to_s
  end

  test "a Rare edition with an order draws no banner, no sell-now button and no direct-sale template, only its orders line" do
    hold(@player, @rare.id, 1)
    buyer_order(900, card: @rare)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select ".sale-order-slot:empty"
    assert_select ".sale-order", false
    assert_select "button[name=order]", false
    assert_select "template[data-listing-form-target=orderTemplate]", false
    assert_select "[role=option][data-ref=?][data-order='']", ref(@rare)
    assert_select ".sale-orders", text: /1 buy order, the best at 900/
    assert_select ".sale-summary button.button--primary[type=submit]", text: /PUT UP FOR SALE/
  end

  test "a direct sale of a Rare is refused above the button and nothing moves" do
    hold(@player, @rare.id, 1)
    order = buyer_order(900, card: @rare)
    sign_in(@player)

    nothing_moves { post_order_sale(order, @rare) }

    assert_response :unprocessable_content
    assert_select ".market-sale__refusal", "A Rare or better is sold at auction, which buy orders back."
    assert_equal "open", order.reload.status
  end

  test "a refused listing with no start typed leaves the start empty beside its error" do
    hold(@player, @rare.id, 1)
    buyer_order(900, card: @rare)
    sign_in(@player)

    post_sale(@rare, starting_price: "", duration_hours: "7")

    assert_response :unprocessable_content
    assert_select "#sale-start[value=?]", ""
  end

  test "the only free edition is chosen with the start prefilled at the lowest order" do
    hold(@player, @rare.id, 1)
    buyer_order(900, card: @rare)
    buyer_order(700, card: @rare, player: accounts_players(:administrator))
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "#sale-start[value=?]", "700"
    assert_select ".sale-orders", text: /2 buy orders, the best at 900/
  end

  test "a closed market draws no orders block" do
    hold(@player, @rare.id, 1)
    buyer_order(card: @rare)
    sign_in(@player)
    @settings = close_market!(first_opened_at: 2.days.ago)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select ".sale-orders-slot", false
    assert_select "[data-orders='']"
  end

  test "a closed market draws no banner" do
    hold(@player, @uncommon.id, 1)
    buyer_order
    sign_in(@player)
    @settings = close_market!(first_opened_at: 2.days.ago)

    get new_market_sale_path(locale: :en, ref: ref(@uncommon))

    assert_select ".sale-order-slot", false
    assert_select "template[data-listing-form-target=orderTemplate]", false
  end

  test "selling to the order serves it and lands on Mettre en vente with the sold panel" do
    hold(@player, @uncommon.id, 2)
    order = buyer_order
    sign_in(@player)

    post_order_sale(order, card: @uncommon.card.slug)

    assert_redirected_to new_market_card_sale_path(locale: :en, slug: @uncommon.card.slug)
    assert_response :see_other
    assert_equal "served", order.reload.status
    follow_redirect!
    assert_select ".market-outcome--success h2[tabindex='-1'][data-row-focus-target=heading]", "SOLD"
    assert_select ".market-outcome__body", text: /Green Hills is sold to a buy order. You receive 810/
  end

  test "the sell-to-order button posts the listing form's token to its own address under forgery protection" do
    hold(@player, @uncommon.id, 1)
    order = buyer_order
    sign_in(@player)
    ActionController::Base.allow_forgery_protection = true

    get new_market_sale_path(locale: :en, ref: ref(@uncommon))
    token = css_select("form#listing-form input[name=authenticity_token]").first["value"]
    post_order_sale(order, authenticity_token: token)

    assert_response :see_other
    assert_equal "served", order.reload.status
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "a better order placed meanwhile is refused inline: the banner redraws it with its sentence and nothing moves" do
    hold(@player, @uncommon.id, 1)
    seen = buyer_order
    better = buyer_order(1_000, player: accounts_players(:administrator))
    sign_in(@player)

    nothing_moves { post_order_sale(seen) }

    assert_response :unprocessable_content
    assert_select ".sale-order-slot .sale-order button[name=order][value=?]", better.token
    assert_select ".sale-order__refusal[role=alert][tabindex='-1']", "A better order just arrived: 1,000 PiCoins. Check it, then validate again."
    assert_equal "open", seen.reload.status
  end

  test "an order served meanwhile is refused with the served line, the no-order line drawn" do
    hold(@player, @uncommon.id, 1)
    seen = buyer_order
    seen.update_columns(status: "cancelled")
    sign_in(@player)

    nothing_moves { post_order_sale(seen) }

    assert_response :unprocessable_content
    assert_select ".sale-order-slot .sale-order-none"
    assert_select ".sale-order__refusal[role=alert]", "This buy order has just been served. Check the new best order, then validate again."
  end

  test "an order changed meanwhile while the market closed is refused above the button, no banner being drawn" do
    hold(@player, @uncommon.id, 1)
    seen = buyer_order
    seen.update_columns(status: "cancelled")
    sign_in(@player)
    @settings = close_market!(first_opened_at: 2.days.ago)

    nothing_moves { post_order_sale(seen) }

    assert_response :unprocessable_content
    assert_select ".sale-order-slot", false
    assert_select ".market-sale__refusal", "This buy order has just been served. Check the new best order, then validate again."
  end

  test "a stale settings version refuses the direct sale like a listing" do
    hold(@player, @uncommon.id, 1)
    order = buyer_order

    sign_in(@player)
    nothing_moves { post_order_sale(order, settings: "stale") }

    assert_response :unprocessable_content
    assert_select ".market-sale__refusal", text: /The amounts changed/
  end

  test "a visitor's direct sale is refused and writes nothing" do
    order = buyer_order

    assert_no_difference -> { Game::Market::LedgerEntry.count } do
      post_order_sale(order)
    end

    assert_response :see_other
    assert_equal "open", order.reload.status
  end

  test "the eleventh direct sale of a minute is throttled" do
    sign_in(@player)
    order = buyer_order

    with_counting_rate_limit(Market::SalesController) { 11.times { post_order_sale(order) } }

    assert_redirected_to new_market_sale_path(locale: :en)
  end

  def wanted_by_goal(card_season, *players)
    Game::Market::Wanted.insert_all(players.map { { player_id: it.id, card_id: card_season.card_id, reason: "goal", rarities: nil } })
  end

  test "a wanted cell carries its seeker count as a badge and in its name, and the chip counts the wanted editions" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    wanted_by_goal(@rare, accounts_players(:moderator), accounts_players(:administrator))
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_select "[role=option][data-ref=?]", ref(@rare) do |cell|
      assert_select cell, ".sale-cell__wanted[aria-hidden=true]", "DEMANDÉE · 2"
      assert_match(/, demandée par 2 joueurs\z/, cell.first["aria-label"])
    end
    assert_select "[role=option][data-ref=?] .sale-cell__wanted", ref(@common), false
    assert_select ".filter-chip input[name='filter[wanted]'][aria-label=?]:not([checked])", "Voulues par d'autres, 1 carte"
    assert_select ".filter-chip", text: "VOULUES PAR D'AUTRES · 1"
    assert_no_match(/(?:data-[a-z-]+|id|name|value)="#{@rare.id}"/, response.body)
  end

  test "the wanted chip keeps the wanted editions, says how many, and the page links carry it" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    wanted_by_goal(@rare, accounts_players(:moderator))
    sign_in(@player)

    get new_market_sale_path(locale: :en, filter: { wanted: "1" })

    assert_select "[role=option]", 1
    assert_select "[role=option][data-ref=?]", ref(@rare)
    assert_select "#sale-results-status", "1 card wanted by other players"
    assert_select "input[name='filter[wanted]'][checked]"
    assert_select "#sale-results input[type=hidden][name='filter[wanted]'][value='1']"
    assert_select ".filters__count:not([hidden])"
  end

  test "with nothing wanted the wanted chip reads zero and keeps the grid's empty line" do
    hold(@player, @common.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :fr, filter: { wanted: "1" })

    assert_select ".filter-chip", text: "VOULUES PAR D'AUTRES · 0"
    assert_select "#sale-results-status", "Aucune carte voulue par d'autres joueurs"
    assert_select ".sale-grid__empty"
  end

  test "the Confier grid offers no wanted chip" do
    hold(@player, @rare.id, 2)
    wanted_by_goal(@rare, accounts_players(:moderator))
    sign_in(@player)

    get new_market_entrustment_path(locale: :en)

    assert_select "input[name='filter[wanted]']", false
  end

  private

  def number_orders_far_from_page_numbers
    Game::Market::Order.connection.execute("SELECT setval(pg_get_serial_sequence('game_market_orders', 'id'), 900000000)")
  end
end
