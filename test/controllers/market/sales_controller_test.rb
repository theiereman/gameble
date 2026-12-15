require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/counting_rate_limit"
require_relative "../../support/singleton_stub"
require_relative "../../support/market_auctions"
require_relative "../../support/market_orders"
require_relative "../../../app/domains/market/test/support/market_wallets"
require_relative "../../../app/domains/game/test/support/capacity_slots"
require_relative "../../../app/domains/market/test/support/market_prices"
require_relative "../../../app/domains/market/test/support/market_archive"
require_relative "../../../app/domains/catalog/test/support/season_records"
require_relative "../../../app/domains/game/test/support/holdings"
require_relative "../../../app/domains/market/test/support/market_auctions"
require_relative "../../../app/domains/market/test/support/market_listings"
require_relative "../../../app/domains/catalog/test/support/card_seasons"

class Market::SalesControllerTest < ActionDispatch::IntegrationTest
  include MarketWallets
  include CapacitySlots
  include MarketPrices
  include MarketArchive
  include SeasonRecords
  include Holdings
  include MarketAuctions
  include MarketListings
  include SteamSignIn
  include Holdings
  include MarketSettings
  include CountingRateLimit
  include SingletonStub
  include MarketAuctions
  include MarketOrders
  include CardSeasons

  setup do
    number_orders_far_from_page_numbers
    @player = accounts_players(:player)
    @epic = catalog_card_seasons(:portal_one)
    @rare = catalog_card_seasons(:rare_card_one)
    @common = catalog_card_seasons(:common_card_one)
    delete_market_settings!
    @settings = open_market!
    fund(500)
  end

  def fund(amount) = fund!(@player, amount, settings: @settings)

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  def post_sale(card_season = @epic, headers: {}, **overrides)
    post market_sales_path(locale: :en), params: { settings: @settings.token, ref: ref(card_season), starting_price: "223",
      duration_hours: "24", **overrides }, headers:
  end

  def nothing_moves(&)
    assert_no_difference([ -> { listing_count }, -> { ledger_entry_count }, -> { Game::HoldingFacts.call.sum(:reserved) } ], &)
  end

  test "the page draws one cell per edition with a free copy, and a GET writes nothing" do
    hold(@player, @rare.id, 3, reserved: 1)
    hold(@player, @epic.id, 1)
    hold(@player, catalog_card_seasons(:uncommon_card_one).id, 1, reserved: 1)
    sign_in(@player)

    assert_no_difference [ -> { Game::HoldingFacts.call.sum(:quantity) }, -> { ledger_entry_count }, -> { wallet_count } ] do
      get new_market_sale_path(locale: :en)
    end

    assert_response :success
    assert_select "input[name=settings][value=?]", @settings.token
    assert_select "form#listing-form[data-controller=listing-form][data-layout=wide][data-chosen=false]"
    assert_select "[role=listbox] [role=option]", 2
    assert_select "[role=option]:last-child[data-ref=?][data-free=2][data-minimum=78][data-stamp=20][aria-selected=false][tabindex='-1']", ref(@rare)
    assert_select "[role=option]:first-child[data-ref=?][data-free=1][tabindex='0']", ref(@epic)
    assert_select "[role=option]:last-child .sale-cell__minimum .picoin-amount__figure", "78"
    assert_select "[role=option]:first-child .card"
    assert_select ".sale-fields[inert]"
    assert_select "input[name=ref][value='']"
    assert_select "[style]", false
    assert_select "button[name=order]", false
    assert_select ".sale-order, .sale-order-slot, template[data-listing-form-target=orderTemplate]", false
  end

  test "a Common or an Uncommon is left out of the grid, which says what the market sells" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 3)
    hold(@player, catalog_card_seasons(:uncommon_card_one).id, 2)
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_select "[role=option]", 1
    assert_select "[role=option][data-ref=?]", ref(@rare)
    assert_select ".market-sale__sold", "Le marché vend les cartes Rares et plus\u202F: confiez les autres ou échangez-les avec un ami."
    assert_equal %w[rare epic legendary], css_select("input[name='filter[rarities][]']").map { it["value"] }

    get new_market_sale_path(locale: :en, ref: ref(@common))
    assert_select "input[name=ref][value=?]", ref(@rare)
  end

  test "a player holding only Commons reads why nothing can be sold" do
    hold(@player, @common.id, 3)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "form#listing-form", false
    assert_select ".market-sale__notice", /No card available to sell\. The market sells Rare cards and above/
  end

  test "a posted Common or Uncommon is refused above the grid, in JSON too, and nothing moves" do
    hold(@player, @rare.id, 1)
    hold(@player, @common.id, 1)
    uncommon = catalog_card_seasons(:uncommon_card_one)
    hold(@player, uncommon.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@common, starting_price: "13") }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", "The market sells Rare cards and above. Entrust this card or trade it with a friend."

    nothing_moves { post_sale(uncommon, starting_price: "34", headers: { "Accept" => "application/json" }) }

    assert_response :unprocessable_content
    assert_equal "The market sells Rare cards and above. Entrust this card or trade it with a friend.", response.parsed_body.dig("error", "message")
    assert_predicate response.parsed_body.dig("error", "code"), :present?
  end

  test "the direct sale to an order has no address" do
    sign_in(@player)

    post "/en/market/sell/order", params: { settings: @settings.token, ref: ref(@rare), order: "token" }

    assert_response :not_found
  end

  def open_sales!(count)
    count.times do
      listing!(seller: @player, card_season: @rare, settings: @settings, starting_price: 78, ends_at: 1.day.from_now)
    end
  end

  test "at the limit the form shows the next slot's price and its submit opens the slot purchase, the chosen copy carried" do
    hold(@player, @rare.id, 1)
    open_sales!(5)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_response :success
    assert_select ".market-sale__region[data-controller=purchase-dialog]"
    assert_select "#sale-slots", text: /Your 5 sale slots are taken: a sale that ends frees one, and the next slot costs\s+500/
    assert_select ".sale-summary__submit a.button[aria-haspopup=dialog][aria-describedby=sale-slots][data-action='purchase-dialog#open'][href=?]",
      new_slot_purchase_path(locale: :en, capacity: "sales", slot: 6, ref: ref(@rare)), "GET SLOT 6"
    assert_select ".sale-summary button[type=submit]", false
    assert_select "form#listing-form[data-listing-form-open-value=false]"
    assert_select "dialog#slot-purchase-dialog turbo-frame#slot-purchase[target=_top]"
    assert_select "form#listing-form dialog", false
  end

  test "a sixth sale posted anyway is refused on the slots line and nothing moves" do
    hold(@player, @rare.id, 1)
    open_sales!(5)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78") }

    assert_response :unprocessable_content
    assert_select "#sale-slots[role=alert][tabindex='-1']"
    assert_select ".market-sale__refusal", false

    nothing_moves { post_sale(@rare, starting_price: "78", headers: { "Accept" => "application/json" }) }
    assert_equal "All your sale slots are taken: a sale that ends, is cancelled or is withdrawn frees one.", response.parsed_body.dig("error", "message")
  end

  test "a sixth sale posted by a seller with no copy left to list is refused in words, with no form to carry the slots line" do
    hold(@player, @rare.id, 1, reserved: 1)
    open_sales!(5)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78") }

    assert_response :unprocessable_content
    assert_select "form#listing-form", false
    assert_select "#sale-slots", false
    assert_select ".market-sale__refusal[role=alert]", "All your sale slots are taken: a sale that ends, is cancelled or is withdrawn frees one."
  end

  test "at the limit a card's own sale form aims the slot purchase at that card, so the bought slot returns to it" do
    hold(@player, @rare.id, 1)
    open_sales!(5)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @rare.card.slug)

    assert_response :success
    assert_select ".sale-summary__submit a.button[data-action='purchase-dialog#open'][href=?]",
      new_slot_purchase_path(locale: :en, capacity: "sales", slot: 6, card: @rare.card.slug, ref: ref(@rare)), "GET SLOT 6"
  end

  test "a bought slot lets the sixth sale open, and under the limit nothing about slots shows" do
    hold(@player, @rare.id, 2)
    open_sales!(5)
    own_slots(@player, kind: :sale, bought: 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))
    assert_select "#sale-slots", false
    assert_select ".sale-summary button[type=submit]:not([disabled])"
    assert_select "[data-controller=purchase-dialog]", false

    assert_difference(-> { listing_count }, 1) { post_sale(@rare, starting_price: "78") }
    assert_response :see_other
  end

  test "above the limit or at the ceiling no slot is offered: the form says the slots are taken and its button is disabled" do
    hold(@player, @rare.id, 1)
    open_sales!(7)
    sign_in(@player)

    get new_market_sale_path(locale: :fr, ref: ref(@rare))

    assert_select "#sale-slots", "Tous vos emplacements de vente sont pris\u202F: une vente terminée, annulée ou retirée en libère un."
    assert_select ".sale-summary button[disabled][aria-describedby=?]", "sale-slots sale-rules", text: /METTRE EN VENTE/
    assert_select "[data-controller=purchase-dialog]", false

    open_sales!(3)
    own_slots(@player, kind: :sale, bought: 5)
    get new_market_sale_path(locale: :fr, ref: ref(@rare))

    assert_select ".sale-summary__submit a", false
    assert_select ".sale-summary button[disabled]"
  end

  test "a closed market offers no slot" do
    hold(@player, @rare.id, 1)
    open_sales!(5)
    sign_in(@player)
    close_market!(first_opened_at: 2.days.ago)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select ".sale-summary__submit a", false
    assert_select ".sale-summary button[disabled]"
  end

  test "the form carries its fields, the three durations with the preselected one, the lines and the button" do
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@epic), start: "15", relisting: "1")

    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@epic)
    assert_select "input[name=starting_price][value='15']"
    assert_select ".market-sale__relisting", "These amounts are those of your previous sale."
  end

  test "an unknown ref and non-digit amounts in a prefill are ignored" do
    hold(@player, @rare.id, 2)
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: "nothing:1", start: "15", relisting: "1")
    assert_select "[role=option][aria-selected=true]", false
    assert_select "input[name=starting_price][value='']"
    assert_select ".market-sale__relisting", false

    get new_market_sale_path(locale: :en, ref: ref(@epic), start: "12x")
    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@epic)
    assert_select "input[name=starting_price][value='']"
  end

  test "with nothing free to list the page says so and points to the capsules" do
    hold(@player, @epic.id, 1, reserved: 1)
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_response :success
    assert_select ".market-sale__notice", /Aucune carte disponible à la vente\./
    assert_select ".market-sale__notice a[href=?]", booster_path(locale: :fr), "OUVRIR UNE CAPSULE"
    assert_select "form#listing-form", false
  end

  test "a visitor reads a sign-in panel with no form" do
    hold(@player, @epic.id, 1)

    get new_market_sale_path(locale: :en)

    assert_response :success
    assert_select ".market-sale__notice a[href=?]", sign_in_path(locale: :en)
    assert_select "form#listing-form", false
    assert_select ".balance-chip", false
  end

  test "while the first closed version exists the form is not shown to a player with nothing to sell and the closed panel reads" do
    forget_market!
    Game::Market::CreateFirstSettings.new.call.value!
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_response :success
    assert_select ".market-sale__notice", /closed/
    assert_select "button[disabled]"
  end

  test "a suspended market shows the banner and a disabled button with a link back to the market" do
    close_market!(first_opened_at: 2.days.ago)
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 2)
    sign_in(@player)

    assert_difference -> { listing_count }, 1 do
      assert_difference -> { stamp_entry_count }, 1 do
        post_sale(starting_price: "250", duration_hours: "72")
      end
    end

    listing = latest_listing
    assert_redirected_to market_listing_path(locale: :en, token: listing.token)
    assert_response :see_other
    assert_equal [ 250, 72 ], [ listing.starting_price, listing.duration_hours ]
    assert_equal 1, reserved_copies_of(@player, @epic.id)
    assert_equal 450, Game::Market::Balance.call(@player).available
  end

  test "a sale posted through Turbo draws the screen again in place without the edition now up for sale" do
    hold(@player, @epic.id, 2)
    hold(@player, @rare.id, 2)
    sign_in(@player)

    assert_difference -> { listing_count }, 1 do
      post_sale(headers: { "Accept" => "text/vnd.turbo-stream.html" }, filter: { doubles: "1" })
    end

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=replace][target=market-sale-region]"
    assert_select "turbo-stream .market-sale__listed", text: /Portal.*is up for sale/m
    assert_select "turbo-stream [role=option]", 1
    assert_select "turbo-stream [role=option][data-ref=?]", ref(@rare)
    assert_select "turbo-stream input[name='filter[doubles]']"
  end

  test "a quick sale asked in JSON lists the card and answers created" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    assert_difference -> { listing_count }, 1 do
      post_sale(headers: { "Accept" => "application/json" })
    end

    assert_response :created
  end

  test "a quick sale refused in JSON answers the refusal's message, its amount filled in" do
    set_available(@player, 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78", headers: { "Accept" => "application/json" }) }

    assert_response :unprocessable_content
    assert_equal "You are short of 19 PiCoins for the stamp.", response.parsed_body.dig("error", "message")
  end

  test "a start under the minimum is refused under the field with the minimum, the typed amounts kept and nothing charged" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(starting_price: "200", duration_hours: "72") }

    assert_response :unprocessable_content
    assert_select "#sale-start-error", "At least 223 for a epic."
    assert_select "input[name=starting_price][value='200'][aria-invalid=true]"
    assert_select "input[name=starting_price][aria-describedby=?]", "sale-start-hint sale-start-error"
    assert_select "input[name=duration_hours][value=72][checked]"
    assert_select "[role=option][aria-selected=true][data-ref=?]", ref(@epic)
    assert_equal 500, Game::Market::Balance.call(@player).available
  end

  test "a short stamp names the shortfall, not the stamp, and links to Confier" do
    set_available(@player, 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@rare, starting_price: "78") }

    assert_response :unprocessable_content
    assert_select ".sale-summary .sale-summary__short[role=alert]:not([hidden])", text: /You are short of 19 PiCoins for the stamp\./
    assert_select ".sale-summary .sale-summary__short a[href=?]", new_market_entrustment_path(locale: :en), "ENTRUST CARDS"
    assert_select "input[name=starting_price][value='78']"
  end

  test "a stamp the balance cannot pay shows in red with its shortfall before any post, the button described by it" do
    set_available(@player, 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @rare.card.slug)

    assert_select ".sale-line--short[data-listing-summary-target=stampLine]"
    assert_select ".sale-summary__short:not([role]):not([hidden]) [data-listing-summary-target=shortText]", "You are short of 19 PiCoins for the stamp."
    assert_select ".sale-summary__submit button[type=submit][aria-describedby=?]", "sale-short sale-rules"
    assert_select "form[data-listing-form-available-value='1']"
  end

  test "an amount that is not a price is refused 422 under its field, with the values kept" do
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 3)
    sign_in(@player)

    [ "1,800", "1 800", "1\u00A0800" ].each { post_sale(starting_price: it, duration_hours: "72") }

    assert_equal [ 1_800 ] * 3, latest_listings(3).map(&:starting_price)
  end

  test "a start grouped wrongly is refused like any other non-price, and comes back as typed" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    [ "12,5", "1,0000", "1,000 000" ].each do |start|
      nothing_moves { post_sale(starting_price: start, duration_hours: "72") }

      assert_response :unprocessable_content
      assert_select "#sale-start-error", "Enter a whole number of PiCoins, above zero."
      assert_select "input[name=starting_price][value=?]", start
    end
  end

  test "a duration outside the three is refused under the duration group with no duration checked" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(starting_price: "250", duration_hours: "5") }

    assert_response :unprocessable_content
    assert_select "fieldset[aria-describedby=sale-duration-error][aria-invalid=true]"
    assert_select "#sale-duration-error", "Choose one of the listed durations."
    assert_select "input[name=duration_hours][checked]", false
    assert_select "input[name=starting_price][value='250']"
  end

  test "a copy that is gone is refused above the grid and drops out of it" do
    hold(@player, @epic.id, 1, reserved: 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(@epic) }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", "This card is no longer available."
    assert_select "[role=option][data-ref=?]", ref(@epic), false
    assert_select "[role=option][data-ref=?]", ref(@rare)
  end

  test "an unknown ref is a copy that is gone" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    nothing_moves { post_sale(ref: "nothing:1") }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", "This card is no longer available."
  end

  test "an edition with no rarity is refused above the grid and left out of it" do
    hold(@player, @epic.id, 1)
    hold(@player, @rare.id, 1)
    sign_in(@player)
    @epic.update_columns(rarity: nil)

    nothing_moves { post_sale(@epic) }

    assert_response :unprocessable_content
    assert_select ".sale-grid .market-sale__refusal", text: /no rarity yet/
    assert_select "[role=option][data-ref=?]", ref(@epic), false
  end

  test "a stale version redraws the new amounts and keeps what was typed, charging nothing" do
    hold(@player, @epic.id, 1)
    sign_in(@player)
    stale = @settings.token
    @settings = open_market!(minimum_price_epic: 230)

    nothing_moves { post market_sales_path(locale: :en), params: { settings: stale, ref: ref(@epic), starting_price: "225", duration_hours: "72" } }

    assert_response :unprocessable_content
    assert_select ".sale-summary .market-sale__refusal", text: /amounts changed/
    assert_select "input[name=settings][value=?]", @settings.token
    assert_select "[role=option][data-minimum=230]"
    assert_select "input[name=starting_price][value='225']"
    assert_select "input[name=duration_hours][value=72][checked]"
    assert_equal 500, Game::Market::Balance.call(@player).available
  end

  test "a busy market keeps what was typed" do
    hold(@player, @epic.id, 1)
    sign_in(@player)

    with_ledger_deadlock do
      nothing_moves { post_sale(starting_price: "250") }
    end

    assert_response :unprocessable_content
    assert_select ".sale-summary .market-sale__refusal", text: /The Archives are busy/
    assert_select "input[name=starting_price][value='250']"
  end

  test "a closed market refuses the post and draws the closed panel" do
    hold(@player, @epic.id, 1)
    sign_in(@player)
    @settings = close_market!(first_opened_at: 2.days.ago)

    nothing_moves { post_sale }

    assert_response :unprocessable_content
    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select ".market-sale__refusal", false
  end

  test "a visitor's post is refused with sign_in_required and writes nothing" do
    hold(@player, @epic.id, 1)

    nothing_moves { post_sale }
    assert_response :see_other

    nothing_moves { post market_sales_path(locale: :en, format: :json), params: { settings: @settings.token, ref: ref(@epic), starting_price: "223", duration_hours: "24" } }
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
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_card_sale_path(locale: :en, slug: @epic.card.slug)
    assert_response :success
    assert_select "#market-suspended-banner a[href=?]", market_path(locale: :en)
    assert_select "button[disabled]"

    get new_market_sale_path(locale: :en, ref: ref(@epic), start: "20", relisting: 1)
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
    average_price!(@rare, average: 150, sales_used: 5)
    average_price!(@epic, average: 800, sales_used: 2)
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "[role=option][data-ref=?] .sale-cell__price .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
    assert_select "[role=option][data-ref=?] .sale-cell__price .average-price__few", ref(@epic), "few sales"
    assert_select "[role=option][data-ref=?][aria-label$=?]", ref(@rare), "average price 150 PiCoins"
    assert_select "[role=option] template[data-listing-form-target=priceTemplate]", 2
    assert_select "[role=option][data-ref=?] template[data-ref=?]", ref(@rare), ref(@rare)
    assert_select ".sale-price[data-listing-fields-target=priceSlot][data-ref='']"
    assert_select ".sale-price .average-price", false
  end

  test "an edition without any sale says so, in the cell and the form" do
    after_the_first_opening
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select "[role=option] .sale-cell__price .average-price--none", "No sale"
    assert_select ".sale-price[data-ref=?] .average-price--none", ref(@epic)
    assert_select ".sale-price .sale-field__label", "Average price"
  end

  test "a single free edition opens chosen with its price already in the form, with its sale count" do
    after_the_first_opening
    average_price!(@rare, average: 150, sales_used: 5)
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en)

    assert_select ".sale-price[data-ref=?] .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
    assert_select ".sale-price .average-price__basis", "Based on 5 sales"
  end

  test "a refused post keeps the chosen edition's price in the form" do
    after_the_first_opening
    average_price!(@rare, average: 150, sales_used: 5)
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
    sign_in(@player)

    post_sale(@rare, starting_price: "10")

    assert_response :unprocessable_content
    assert_select ".sale-price[data-ref=?] .picoin-amount[aria-label='150 PiCoins']", ref(@rare)
  end

  test "no price, slot or template shows before the market's first opening" do
    average_price!(@rare, average: 150, sales_used: 5)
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
    seasons = published_seasons!(numbers)
    rows = seasons.each_with_index.map { |season_id, index| { card_id: card_season.card_id, season_id:, prestige_score: 0.5, rating: 50, rarity: card_season.rarity, number: index + 1 } }
    insert_card_seasons!(rows).each { hold(@player, it, 1) }
  end

  test "the page draws sixty cells and links the next page, which answers a stream that appends its cells" do
    hold(@player, @rare.id, 1)
    editions_of(@epic, 60)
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

  test "the redirect a Turbo form follows to the form, still asking for a stream, gets the whole screen with the copy chosen" do
    hold(@player, @rare.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare)), headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "turbo-stream", false
    assert_select "#listing-form .sale-cell[aria-selected=true][data-ref=?]", ref(@rare)
  end

  test "the sale form over editions with prices the browser tests are mounted on" do
    after_the_first_opening
    average_price!(@rare, average: 150, sales_used: 5)
    average_price!(@epic, average: 800, sales_used: 3)
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_html_fixture "sale_form_priced", "form#listing-form"
  end

  test "the filters in the query narrow the grid, and a chosen edition the filter hides stays chosen in the form" do
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 2)
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))
    assert_html_fixture "sale_form", "form#listing-form"
    assert_html_fixture "sale_filter", "form#sale-filter"

    get new_market_sale_path(locale: :en, ref: ref(@rare), filter: { query: "", doubles: "1" })
    assert_html_fixture "sale_results_filtered", "turbo-frame#sale-results"

    assert_select "[role=option]", 1
    assert_select "[role=option][data-ref=?]", ref(@epic)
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

  def buyer_order(price = 900, player: accounts_players(:moderator), card: @rare)
    fund!(player, 10_000)
    order!(player, card, price)
  end

  test "an edition with orders says how many wait, prefills the start at the lowest, and carries the prefilled start in its cell and every price in its template" do
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
    order = buyer_order(900, card: @rare)
    buyer_order(700, card: @rare, player: accounts_players(:administrator))
    sign_in(@player)

    get new_market_sale_path(locale: :en, ref: ref(@rare))

    assert_select ".sale-orders-slot[data-ref=?] .sale-orders", ref(@rare), text: /2 buy orders, the best at 900/
    assert_select "#sale-start[value=?]", "700"
    assert_select "[role=option][data-ref=?][data-start=?]", ref(@rare), "700"
    assert_select "[role=option][data-ref=?][data-start='']", ref(@epic)
    assert_select "template[data-listing-form-target=ordersTemplate][data-ref=?] .sale-orders", ref(@rare)
    assert_select "template[data-listing-form-target=ordersTemplate][data-ref=?]", ref(@epic), false
    assert_select "button[name=order]", false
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
    assert_select "[role=option][data-start='']"
  end

  def wanted_by_goal(card_season, *players)
    wanted_by!(players, card_season)
  end

  test "a wanted cell carries its seeker count as a badge and in its name, and the chip counts the wanted editions" do
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
    wanted_by_goal(@rare, accounts_players(:moderator), accounts_players(:administrator))
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_select "[role=option][data-ref=?]", ref(@rare) do |cell|
      assert_select cell, ".sale-cell__wanted[aria-hidden=true]", "DEMANDÉE · 2"
      assert_match(/, demandée par 2 joueurs\z/, cell.first["aria-label"])
    end
    assert_select "[role=option][data-ref=?] .sale-cell__wanted", ref(@epic), false
    assert_select ".filter-chip input[name='filter[wanted]'][aria-label=?]:not([checked])", "Voulues par d'autres, 1 carte"
    assert_select ".filter-chip", text: "VOULUES PAR D'AUTRES · 1"
    assert_no_match(/(?:data-[a-z-]+|id|name|value)="#{@rare.id}"/, response.body)
  end

  test "the wanted chip keeps the wanted editions, says how many, and the page links carry it" do
    hold(@player, @rare.id, 1)
    hold(@player, @epic.id, 1)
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
    hold(@player, @epic.id, 1)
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

  test "the preview sends the commission, the amount received and the opening over the edition's orders" do
    hold(@player, @rare.id, 1)
    buyer_order(900, card: @rare)
    buyer_order(700, card: @rare, player: accounts_players(:administrator))
    sign_in(@player)

    assert_no_difference [ -> { listing_count }, -> { ledger_entry_count } ] do
      get market_sale_preview_path(locale: :en), params: { ref: ref(@rare), starting_price: "1 000" }
    end

    assert_response :success
    commission = commission_on(1_000, @settings)
    assert_equal({ "commission" => commission, "received" => 1_000 - commission, "opening" => nil, "left" => [ 900, 700 ] }, response.parsed_body)
  end

  test "the preview has no figure for a start that is not a price" do
    sign_in(@player)
    get market_sale_preview_path(locale: :en), params: { ref: ref(@rare), starting_price: "abc" }

    assert_equal({ "commission" => nil, "received" => nil, "opening" => nil, "left" => [] }, response.parsed_body)
  end

  test "a visitor gets no preview" do
    get market_sale_preview_path(locale: :en), params: { ref: ref(@rare), starting_price: "700" }

    assert_response :unauthorized
  end

  def number_orders_far_from_page_numbers
    skip_order_ids_to(900_000_000)
  end
end
