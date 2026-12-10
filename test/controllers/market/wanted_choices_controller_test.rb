require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_auctions"
require_relative "../../support/market_listings"
require_relative "../../support/market_orders"
require_relative "../../support/counting_rate_limit"

class Market::WantedChoicesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Holdings
  include MarketSettings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include CountingRateLimit

  STREAM = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }.freeze

  setup do
    Game::Market::Settings.delete_all
    @settings = open_market!(first_opened_at: 1.day.ago)
    @player = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @seeker = accounts_players(:administrator)
    @rare = catalog_card_seasons(:rare_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @legendary = catalog_card_seasons(:legendary_card_one)
    @common = catalog_card_seasons(:common_card_one)
    fund!(@buyer, 5_000)
    @order = order!(@buyer, @epic, 900)
    Game::Market::RebuildWanted.new.call(player: @buyer).value!
    Game::Market::Wanted.insert_all([ @rare, @legendary, @common ].map { { player_id: @seeker.id, card_id: it.card_id, reason: "goal", rarities: nil } })
    [ @rare, @epic, @legendary, @common ].each { hold(@player, it.id, 1) }
  end

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  def selection(*cards) = cards.map { "#{ref(it)}=1" }.join(",")

  def deposited(card) = Game::Market::ArchiveDeposit.find_by(player_id: @player.id, card_season_id: card.id)&.quantity.to_i

  def line(card, choice, price: nil, hours: nil)
    { ref: ref(card), copies: 1, choice:, starting_price: price, duration_hours: hours }.compact
  end

  def validate(lines, selected: [ @epic, @legendary, @rare ], headers: STREAM, **params)
    post market_wanted_choices_path(locale: :fr), headers:,
      params: { settings: @settings.token, selection: selection(*selected), lines: lines.each_with_index.to_h { |each, index| [ index.to_s, each ] }, **params }
  end

  def nothing_moves(&)
    assert_no_difference([ -> { Game::Market::LedgerEntry.count }, -> { Game::Holding.sum(:quantity) }, -> { Game::Market::Listing.count },
      -> { Game::Market::ArchiveDeposit.sum(:quantity) } ], &)
  end

  def drawn_totals = JSON.parse(css_select("form#wanted-table").first["data-wanted-table-totals-value"])

  def line_of(card) = ".wanted-line[data-ref='#{ref(card)}']"

  test "a visitor is sent home from the step and its validation" do
    get new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))
    assert_redirected_to home_path(locale: :fr)

    post market_wanted_choices_path(locale: :fr), params: { selection: selection(@epic) }
    assert_redirected_to home_path(locale: :fr)
  end

  test "the preview sends the totals of the choices posted, as the validation would apply them, and writes nothing" do
    fund!(@player, 1_000)
    sign_in(@player)

    assert_no_difference [ -> { Game::Market::LedgerEntry.count }, -> { Game::Holding.sum(:quantity) } ] do
      get market_wanted_choices_preview_path(locale: :fr), params: { selection: selection(@epic, @rare),
        lines: { "0" => line(@epic, "auction", price: "1 000", hours: "24"), "1" => line(@rare, "entrust") } }
    end

    assert_response :success
    totals = response.parsed_body
    commission = Game::Market::AuctionMath.commission(1_000, @settings.commission_basis_points)
    assert_equal [ 1, 1_000, commission, 1_000 - commission ], totals.values_at("listed", "listedGross", "listedCommission", "listedAmount")
    assert_equal [ 1, @settings.entrustment(:rare) ], totals.values_at("entrusted", "now")
    assert_no_match(/#{@order.token}/, response.body)
  end

  test "a visitor gets no preview" do
    get market_wanted_choices_preview_path(locale: :fr, selection: selection(@epic))

    assert_response :unauthorized
  end

  test "the eleventh validation of a minute is throttled back to the step" do
    sign_in(@player)

    with_counting_rate_limit(Market::WantedChoicesController) do
      11.times { post market_wanted_choices_path(locale: :fr), params: { settings: "stale", selection: selection(@epic) } }
    end

    assert_redirected_to new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))
  end

  test "a step with nothing still set apart leads to the market" do
    sign_in(@player)

    get new_market_wanted_choice_path(locale: :fr, selection: "unknown:1=1")

    assert_redirected_to market_path(locale: :fr)
  end

  test "a Common or an Uncommon set apart draws no line, and alone leads to the market" do
    uncommon = catalog_card_seasons(:uncommon_card_one)
    hold(@player, uncommon.id, 1)
    Game::Market::Wanted.insert_all([ { player_id: @seeker.id, card_id: uncommon.card_id, reason: "goal", rarities: nil } ])
    sign_in(@player)

    get new_market_wanted_choice_path(locale: :fr, selection: selection(@common, uncommon, @rare))
    assert_response :success
    assert_equal [ ref(@rare) ], css_select(".wanted-line").map { it["data-ref"] }
    assert_select "#market-wanted-heading", /1 carte que d'autres joueurs veulent/
    assert_no_match(/Soldat de plomb|Collines vertes/, response.body)

    get new_market_wanted_choice_path(locale: :fr, selection: selection(@common, uncommon))
    assert_redirected_to market_path(locale: :fr)
  end

  test "a refusal whose table is gone meanwhile leads to the market with the refusal" do
    sign_in(@player)
    Game::Holding.where(player_id: @player.id).update_all("reserved = quantity")

    nothing_moves { validate([ line(@epic, "entrust") ], selected: [ @epic ]) }

    assert_redirected_to market_path(locale: :fr)
    assert_equal "Certains choix sont à corriger. Rien n'a été mis en vente ni confié.", flash[:alert]
  end

  test "the table draws each line, best order first, with two choices, the sale room, no order token nor database id, and a GET writes nothing" do
    Game::Market::EditionPrice.create!(card_season_id: @epic.id, average: 1_000, sales_used: 5)
    fund!(@player, 1_000)
    sign_in(@player)

    assert_no_difference [ -> { Game::Market::LedgerEntry.count }, -> { Game::Holding.sum(:quantity) } ] do
      get new_market_wanted_choice_path(locale: :fr, selection: selection(@rare, @epic, @legendary))
    end

    assert_response :success
    assert_select "form#wanted-table[data-controller=wanted-table][data-wanted-table-focus-value=market-wanted-heading][data-wanted-table-preview-url-value=?]", market_wanted_choices_preview_path(locale: :fr)
    assert_equal({ "now" => 0, "entrusted" => 0, "listed" => 3, "overSlots" => 0 }, drawn_totals.slice("now", "entrusted", "listed", "overSlots"))
    assert_select "#market-wanted-heading[tabindex='-1']", /3 cartes que d'autres joueurs veulent/
    assert_equal [ ref(@epic), ref(@legendary), ref(@rare) ], css_select(".wanted-line").map { it["data-ref"] }
    assert_select "#wanted-line-0[data-ref=?]", ref(@epic)
    assert_select ".wanted-line[data-direct], .wanted-line[data-changed], .wanted-line--changed", false
    assert_select "input[name='lines[0][ref]'][value=?]", ref(@epic)
    assert_select "#wanted-line-0-choice[role=radiogroup][aria-label=?]", "Portal, épique, saison 1 : votre choix"
    assert_equal %w[auction entrust], css_select("#wanted-line-0-choice input").map { it["value"] }
    assert_select "#wanted-line-0-choice input[value=entrust][aria-label=?]", "Confier, 150 PiCoins"
    assert_select "#wanted-line-0-choice input[value=auction][aria-describedby=wanted-line-0-auction-note]"
    assert_select "#wanted-line-0 .wanted-line__figure .picoin-amount__figure", "900"
    assert_select "#wanted-line-1 .wanted-line__none", "Aucun ordre"
    assert_select "input[name*='[orders]'], input[value=order]", false
    assert_no_match(/#{@order.token}/, response.body)
    assert_select ".wanted-line [id$='-choice'] input[value=auction][checked]", 3
    assert_select ".wanted-auction[hidden]", false
    assert_select "[data-wanted-dock-target=slots][hidden]", ""
    assert_select "button[type=submit]", "VALIDER LES 3 CHOIX"
    assert_select "button[type=button][aria-haspopup=dialog][aria-describedby=wanted-not-returned]", "TOUT CONFIER QUAND MÊME"
    assert_select "dialog#wanted-all-dialog button[type=submit][name=all][value='1']"
    assert_select "[style]", false
    assert_no_match(/lines\[\d\]\[card_season_id\]|value="#{@epic.id}"/, response.body)
  end

  test "a line opens its auction at the lowest price that would back it" do
    fund!(@seeker, 2_000)
    order!(@seeker, @epic, 1_000)
    fund!(@player, 1_000)
    sign_in(@player)

    get new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))

    assert_response :success
    assert_select "#wanted-line-0-start[value=?]", "900"
    assert_select "#wanted-line-0 .wanted-line__figure .picoin-amount__figure", /1.000/
    assert_select "#wanted-line-0 .wanted-line__none", false
  end

  test "an auction and two entrustments apply together and the market says so" do
    fund!(@player, 100)
    sign_in(@player)

    validate([ line(@rare, "auction", price: "100", hours: "24"), line(@epic, "entrust"), line(@legendary, "entrust") ])

    assert_select "turbo-stream[action=gameble-visit][location=?]", market_path(locale: :fr)
    assert_match(/Vos 3 choix sont appliqués\. Vous avez reçu 1.150 PiCoins\./, flash[:notice])
    assert_equal [ "open", 1, 1 ], [ @order.reload.status, deposited(@epic), deposited(@legendary) ]
    assert_equal [ @rare.id ], Game::Market::Listing.where(seller_id: @player.id).pluck(:card_season_id)
  end

  test "an auction at or below an order converts it and the listing is led by the order" do
    fund!(@player, 100)
    sign_in(@player)

    validate([ line(@epic, "auction", price: "800", hours: "24") ], selected: [ @epic ])

    assert_select "turbo-stream[action=gameble-visit][location=?]", market_path(locale: :fr)
    assert_equal [ "bid", @buyer.id ], [ @order.reload.status, Game::Market::Listing.find_by!(seller_id: @player.id).leader_id ]
  end

  test "fields refused on submit are named under each field and counted in the dock" do
    sign_in(@player)

    nothing_moves do
      validate([ line(@rare, "auction", price: "10", hours: "24"), line(@epic, "auction", price: "300", hours: "24") ], selected: [ @rare, @epic ])
    end

    assert_response :unprocessable_content
    assert_select "#{line_of(@rare)}#wanted-line-1 input#wanted-line-1-start[aria-invalid=true][aria-describedby='wanted-line-1-hint wanted-line-1-start-error']"
    assert_select "#wanted-line-1-start-error", "Au moins 78 pour une rare."
    short = @settings.stamp(:rare) + @settings.stamp(:epic)
    assert_select "#wanted-dock-refusal", "1 prix à corriger. Il vous manque #{short} PiCoins pour les timbres des enchères."
    assert_select "form[data-wanted-table-focus-value=wanted-line-1-start]"
  end

  test "a refused line the table no longer draws is neither flagged nor counted" do
    sign_in(@player)

    nothing_moves do
      validate([ line(@epic, "entrust"), line(@rare, "auction", price: "abc", hours: "24") ], selected: [ @epic ])
    end

    assert_response :unprocessable_content
    assert_select ".wanted-line", 1
    assert_select ".wanted-line__refusal, .wanted-auction [aria-invalid=true]", false
    assert_select "#wanted-dock-refusal", "Certains choix sont à corriger. Rien n'a été mis en vente ni confié."
  end

  test "an auction posted on a Common is refused, the Common still drawing no line, and nothing moves" do
    fund!(@player, 100)
    sign_in(@player)

    nothing_moves do
      validate([ line(@common, "auction", price: "50", hours: "24"), line(@rare, "entrust") ], selected: [ @common, @rare ])
    end

    assert_response :unprocessable_content
    assert_equal [ ref(@rare) ], css_select(".wanted-line").map { it["data-ref"] }
    assert_select "#{line_of(@rare)} [id$='-choice'] input[value=entrust][checked]"
    assert_select "#wanted-dock-refusal", "Certains choix sont à corriger. Rien n'a été mis en vente ni confié."
    assert_equal 1, Game::Holding.find_by!(player_id: @player.id, card_season_id: @common.id).quantity
  end

  test "an order choice, which the table no longer offers, is refused on its line and nothing moves" do
    sign_in(@player)

    nothing_moves do
      validate([ line(@epic, "order"), line(@rare, "auction", price: "100", hours: "24") ], selected: [ @epic, @rare ])
    end

    assert_response :unprocessable_content
    assert_select "#{line_of(@epic)} .wanted-line__refusal", "Ce choix n'existe pas."
    assert_select "#{line_of(@epic)} [id$='-choice'] input[checked]", false
    assert_select "#{line_of(@rare)} [id$='-choice'] input[value=auction][checked]"
    assert_select "#wanted-dock-refusal", "Certains choix sont à corriger. Rien n'a été mis en vente ni confié."
    assert_equal "open", @order.reload.status
  end

  test "auctions past the sale slots left are refused on their lines with the slots sentence, the typed prices kept, and nothing applies" do
    4.times { listing!(seller: @player, card_season: @rare) }
    fund!(@player, 1_000)
    sign_in(@player)

    nothing_moves do
      validate([ line(@epic, "auction", price: "1 234", hours: "24"), line(@rare, "auction", price: "100", hours: "24"),
        line(@legendary, "auction", price: "70 000", hours: "24") ])
    end

    assert_response :unprocessable_content
    assert_equal 2, drawn_totals["overSlots"]
    slots = "Tous vos emplacements de vente sont pris : une vente terminée, annulée ou retirée en libère un."
    assert_select "#{line_of(@epic)} .wanted-line__refusal", false
    assert_select "#{line_of(@rare)} .wanted-line__refusal", slots
    assert_select "#{line_of(@legendary)} .wanted-line__refusal", slots
    assert_match(/\A1.234\z/, css_select("#{line_of(@epic)} input[name$='[starting_price]']").sole["value"])
    assert_select ".wanted-line [id$='-choice'] input[value=auction][checked]", 3
    assert_select "#wanted-dock-refusal", "Certains choix sont à corriger. Rien n'a été mis en vente ni confié."
    assert_equal "open", @order.reload.status
  end

  test "the sale room counts a bought slot and never falls under zero" do
    5.times { listing!(seller: @player, card_season: @rare) }
    fund!(@player, 5_000)
    sign_in(@player)

    get new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))
    assert_select "#wanted-line-0-choice input[value=entrust][checked]"

    fund!(@player, 500)
    Game::BuySlot.new.call(player: @player, kind: :sale, slot: 6, settings_token: @settings.token).value!
    get new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))
    assert_select "#wanted-line-0-choice input[value=auction][checked]"

    2.times { listing!(seller: @player, card_season: @rare) }
    get new_market_wanted_choice_path(locale: :fr, selection: selection(@epic))
    assert_select "#wanted-line-0-choice input[value=entrust][checked]"
  end

  test "a stale settings version redraws the table and keeps the choices" do
    sign_in(@player)

    nothing_moves do
      validate([ line(@epic, "entrust") ], selected: [ @epic ], settings: "stale")
    end

    assert_response :unprocessable_content
    assert_select "#wanted-dock-refusal", /Les montants ont changé/
    assert_select "#wanted-line-0-choice input[value=entrust][checked]"
  end

  test "entrusting all anyway entrusts every set-apart copy and goes back to the market" do
    sign_in(@player)

    validate([ line(@epic, "auction"), line(@rare, "entrust") ], selected: [ @epic, @rare ], all: "1")

    assert_select "turbo-stream[action=gameble-visit][location=?]", market_path(locale: :fr)
    assert_equal [ 1, 1, "open" ], [ deposited(@epic), deposited(@rare), @order.reload.status ]
    assert_match(/PiCoins fabriqués/, flash[:notice])
  end

  test "a copy over the cap at validation is skipped while the rest applies" do
    @settings = open_market!(first_opened_at: 1.day.ago, daily_cap: @settings.entrustment(:rare))
    sign_in(@player)

    validate([ line(@epic, "auction", price: "300", hours: "24"), line(@legendary, "entrust"), line(@rare, "entrust") ])

    assert_select "turbo-stream[action=gameble-visit][location=?]", market_path(locale: :fr)
    assert_equal [ 0, 1 ], [ deposited(@legendary), deposited(@rare) ]
    assert_match(/2 choix sur 3 appliqués/, flash[:notice])
  end

  test "a line the cap lets only part of through counts as applied" do
    @settings = open_market!(first_opened_at: 1.day.ago, daily_cap: @settings.entrustment(:rare))
    Game::Holding.where(player_id: @player.id, card_season_id: @rare.id).update_all(quantity: 2)
    sign_in(@player)

    validate([ line(@epic, "auction", price: "300", hours: "24"), line(@rare, "entrust").merge(copies: 2) ], selected: [ @epic, @rare ])

    assert_select "turbo-stream[action=gameble-visit][location=?]", market_path(locale: :fr)
    assert_equal 1, deposited(@rare)
    assert_match(/Vos 2 choix sont appliqués/, flash[:notice])
  end
end
