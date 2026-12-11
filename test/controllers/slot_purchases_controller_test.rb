require "test_helper"
require_relative "../support/decks"
require_relative "../support/steam_sign_in"
require_relative "../support/game_sets"
require_relative "../support/custom_sets"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/counting_rate_limit"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/capacity_slots"
require_relative "../../app/domains/market/test/support/market_wallets"

# The slot purchase confirmation and the purchase: the next goal, custom set, deck or sale slot at its price; bought, the goal
# control redraws with the goal, or the custom set editor, the new deck's editor or the sale form opens.
class SlotPurchasesControllerTest < ActionDispatch::IntegrationTest
  include Decks
  include CountingRateLimit
  include CustomSets
  include GameSets
  include MarketAuctions
  include MarketSettings
  include SteamSignIn
  include CatalogSets
  include CapacitySlots
  include MarketWallets

  STREAM = { "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

  setup do
    @player = accounts_players(:player)
    @settings = open_market!(first_opened_at: 1.day.ago)
    fund!(@player, 1_000)
  end

  def theme(key) = insert_set(unheld_cards(3), { complete: 3 }, key:, params: { "theme" => key })

  def five_goals
    %w[a1 a2 a3 a4 a5 a6].each { theme(it) }
    %w[a1 a2 a3 a4 a5].each { Game::AddGoal.new.call(player: @player, kind: "theme", key: it).value! }
  end

  def aim = { kind: "theme", key: "a6" }

  def confirmation(capacity: "goals", slot: 6, locale: :fr, **params) = get new_slot_purchase_path(locale:, capacity:, slot:, **params)

  def buy(capacity: "goals", slot: 6, locale: :fr, settings_token: @settings.token, headers: STREAM, **params)
    post slot_purchase_path(locale:, capacity:, slot:), params: { settings_token:, **params }, headers:
  end

  def frame = Nokogiri::HTML5.fragment(css_select("turbo-stream[action=update][target=slot-purchase] template").sole.inner_html)

  def bought(kind) = bought_slots(@player, kind)

  test "a visitor is refused the confirmation and the purchase" do
    confirmation(**aim)
    assert_redirected_to home_path(locale: :fr)

    assert_no_difference(-> { capacity_slot_count }) { buy(capacity: "decks", slot: 4) }
  end

  test "the goal confirmation draws the slot's title, the free count, the price, the balance after and the aim" do
    five_goals
    sign_in(@player)

    confirmation(**aim)

    assert_response :success
    assert_select "turbo-frame#slot-purchase[target=_top] h2#slot-purchase-title" do
      assert_select "span[aria-hidden=true]", "UN 6E OBJECTIF ?"
      assert_select "span.visually-hidden", "Un sixième objectif ?"
    end
    assert_select ".purchase-confirmation__lead",
      "Les 5 premiers objectifs sont gratuits. Un emplacement de plus, gardé pour toujours, et A6 devient votre objectif 6."
    assert_select ".purchase-confirmation__price", /500/
    assert_select ".purchase-confirmation__fact", text: /Solde après\s+500/
    assert_select "form[action='/fr/slots/goals/6'] input[name=settings_token][value=?]", @settings.token
    assert_select "form input[name=kind][value=theme] + input[name=key][value=a6]"
    assert_select "button[type=submit]", "ACHETER · 500"
    assert_no_match(/\b#{@player.id}\b|style=/, response.body.scan(/<turbo-frame.*<\/turbo-frame>/m).sole)
  end

  test "English titles name the slot with its ordinal and article" do
    own_slots(@player, kind: :custom_set, bought: 2)
    sign_in(@player)

    confirmation(capacity: "custom-sets", slot: 8, locale: :en)
    assert_select "#slot-purchase-title span[aria-hidden=true]", "AN 8TH SET?"
    assert_select "#slot-purchase-title .visually-hidden", "An eighth set?"

    confirmation(capacity: "decks", slot: 4, locale: :en)
    assert_select "#slot-purchase-title span[aria-hidden=true]", "A 4TH DECK?"
    assert_select ".purchase-confirmation__lead", "The first 3 decks are free. One more slot, kept for good, then the new deck opens."
  end

  test "an unknown aim, a slot outside the priced ones or no settings version is not found" do
    sign_in(@player)

    confirmation(kind: "theme", key: "pirates")
    assert_response :not_found
    confirmation(capacity: "decks", slot: 3)
    assert_response :not_found
    confirmation(capacity: "decks", slot: 6)
    assert_response :not_found
    forget_market!
    confirmation(capacity: "decks", slot: 4)
    assert_response :not_found
  end

  test "a slot beyond the next one is not found, on the confirmation and on a refused purchase" do
    sign_in(@player)

    confirmation(capacity: "decks", slot: 5)
    assert_response :not_found

    assert_no_difference(-> { capacity_slot_count }) { buy(capacity: "decks", slot: 5) }
    assert_response :not_found
  end

  test "short of PiCoins, the confirmation says by how much, with CONFIER DES CARTES while the market is open only" do
    open_market!(first_opened_at: 1.day.ago, slot_price_deck_4: 1_200)
    sign_in(@player)

    confirmation(capacity: "decks", slot: 4)

    assert_select ".purchase-confirmation__missing", "Il vous manque 200 PiCoins."
    assert_select ".purchase-confirmation__fact", text: /Solde après\s+—\s*aucun/
    assert_select ".purchase-confirmation form", 0
    assert_select "a.button", "CONFIER DES CARTES"

    close_market!(slot_price_deck_4: 1_200)
    confirmation(capacity: "decks", slot: 4)

    assert_select ".purchase-confirmation__missing", "Il vous manque 200 PiCoins."
    assert_select ".purchase-confirmation a.button", 0
    assert_select ".market-dialog__actions button", "ANNULER"
  end

  test "a slot bought meanwhile is drawn closed, with the line that says so" do
    own_slots(@player, kind: :deck, bought: 1)
    sign_in(@player)

    confirmation(capacity: "decks", slot: 4)

    assert_select ".purchase-confirmation__refusal", "Cet emplacement est déjà acheté."
    assert_select ".purchase-confirmation form", 0

    assert_no_difference(-> { ledger_entry_count }) { buy(capacity: "decks", slot: 4) }
    assert_response :unprocessable_content
    assert_equal "Cet emplacement est déjà acheté.", frame.at_css(".purchase-confirmation__refusal").text
  end

  test "a price changed meanwhile is refused and the new price drawn with the settings line" do
    sign_in(@player)
    newer = open_market!(first_opened_at: 1.day.ago, slot_price_deck_4: 900)

    assert_no_difference(-> { capacity_slot_count }) { buy(capacity: "decks", slot: 4, locale: :en) }

    assert_response :unprocessable_content
    assert_includes frame.at_css(".purchase-confirmation__refusal").text, "The amounts changed while you were choosing."
    assert_equal newer.token, frame.at_css("input[name=settings_token]")["value"]
    assert_equal "BUY · 900", frame.at_css("button[type=submit]").text.strip
  end

  test "a goal slot bought redraws the control with goal 6 and the bought line, by morph" do
    five_goals
    sign_in(@player)

    buy(**aim)

    assert_response :ok
    assert_equal 1, bought("goal")
    assert_select "turbo-stream[action=replace][target=set-album-goal][method=morph]"
    control = Nokogiri::HTML5.fragment(css_select("turbo-stream template").sole.inner_html)
    assert_equal "6Objectif 6 · Retirer", control.at_css("#set-album-goal.goal-control--set[data-goal-control-bought-value=true] button.goal-button").text.squish
    status = control.at_css("p.goal-control__refusal--bought[role=status]")
    assert_equal "6E OBJECTIF ACHETÉ", status.at_css("[aria-hidden=true]").text
    assert_equal "Sixième objectif acheté", status.at_css(".visually-hidden").text
    assert_includes status.text, "A6 est votre objectif 6."
    assert_nil control.at_css("dialog")
  end

  test "a goal slot bought without Turbo returns to the album with the bought line" do
    five_goals
    sign_in(@player)

    buy(headers: {}, **aim)

    assert_redirected_to "/fr/library/theme/a6"
    assert_equal "Sixième objectif acheté · A6 est votre objectif 6.", flash[:notice]
  end

  test "a custom set slot bought opens the editor on the Collection" do
    5.times { create_custom_set(@player, name: "Set #{it}") }
    sign_in(@player)

    assert_no_difference(-> { custom_set_count }) { buy(capacity: "custom-sets") }

    assert_redirected_to "/fr/library"
    follow_redirect!
    assert_select "dialog#custom-set-editor[open] input#custom-set-name[autofocus]"
  end

  test "a deck slot bought opens the editor on a new deck" do
    3.times { |index| new_deck(@player, name: "Deck #{index}") }
    sign_in(@player)

    assert_no_difference(-> { Game::Deck.count }) { buy(capacity: "decks", slot: 4) }

    assert_redirected_to "/fr/duels/decks/new"
    follow_redirect!
    assert_select "#deck-editor form.deck-save[action='/fr/duels/decks']"
  end

  test "the sale slot confirmation draws its title, the free count, the price and the copy to come back to, in both languages" do
    sign_in(@player)

    confirmation(capacity: "sales", slot: 6, ref: "blue-depths:1")

    assert_response :success
    assert_select "turbo-frame#slot-purchase[target=_top] h2#slot-purchase-title" do
      assert_select "span[aria-hidden=true]", "UN 6E EMPLACEMENT DE VENTE\u202F?"
      assert_select "span.visually-hidden", "Un sixième emplacement de vente\u202F?"
    end
    assert_select ".purchase-confirmation__lead",
      "Les 5 premières ventes ouvertes en même temps sont gratuites. Un emplacement de plus, gardé pour toujours, puis votre mise en vente revient."
    assert_select ".purchase-confirmation__price", /500/
    assert_select ".purchase-confirmation__fact", text: /Solde après\s+500/
    assert_select "form[action='/fr/slots/sales/6'] input[name=settings_token][value=?]", @settings.token
    assert_select "form[action='/fr/slots/sales/6'] input[name=ref][value='blue-depths:1']"
    assert_select "button[type=submit]", "ACHETER · 500"

    confirmation(capacity: "sales", slot: 6, locale: :en)

    assert_select "#slot-purchase-title span[aria-hidden=true]", "A 6TH SALE SLOT?"
    assert_select "#slot-purchase-title .visually-hidden", "A sixth sale slot?"
    assert_select ".purchase-confirmation__lead", "The first 5 sales open at once are free. One more slot, kept for good, then your sale form comes back."
    assert_select "form[action='/en/slots/sales/6'] input[name=ref]", 0
  end

  test "a sale slot outside the priced ones or beyond the next one is not found" do
    sign_in(@player)

    [ 5, 7, 11 ].each do |slot|
      confirmation(capacity: "sales", slot:)
      assert_response :not_found
    end

    assert_no_difference(-> { capacity_slot_count }) { buy(capacity: "sales", slot: 7) }
    assert_response :not_found
  end

  test "a visitor is refused the sale slot's confirmation and its purchase" do
    confirmation(capacity: "sales", slot: 6, ref: "blue-depths:1")
    assert_redirected_to home_path(locale: :fr)

    assert_no_difference([ -> { capacity_slot_count }, -> { ledger_entry_count } ]) { buy(capacity: "sales", slot: 6, ref: "blue-depths:1") }
    assert_equal 5, Game::Capacity.limit(@player, :sale)
  end

  test "a sale slot bought returns to the sale form with the copy chosen carried, its PiCoins gone and the limit raised" do
    sign_in(@player)

    buy(capacity: "sales", slot: 6, ref: "blue-depths:1")

    assert_redirected_to new_market_sale_path(locale: :fr, ref: "blue-depths:1")
    assert_response :see_other
    assert_equal [ 1, 6 ], [ bought("sale"), Game::Capacity.limit(@player, :sale) ]
    assert_equal 500, Game::Market::Balance.call(@player).available
  end

  test "a sale slot bought from a card's sale form returns to that card's form with the copy chosen" do
    sign_in(@player)

    confirmation(capacity: "sales", slot: 6, ref: "blue-depths:1", card: "blue-depths")
    assert_select "form[action='/fr/slots/sales/6'] input[name=card][value='blue-depths']"
    assert_select "form[action='/fr/slots/sales/6'] input[name=ref][value='blue-depths:1']"

    buy(capacity: "sales", slot: 6, ref: "blue-depths:1", card: "blue-depths")

    assert_redirected_to new_market_card_sale_path(locale: :fr, slug: "blue-depths", ref: "blue-depths:1")
    assert_response :see_other
    assert_equal 6, Game::Capacity.limit(@player, :sale)
  end

  test "a sale slot bought with a card nobody knows returns to the general sale form" do
    sign_in(@player)

    buy(capacity: "sales", slot: 6, ref: "blue-depths:1", card: "no-such-card")

    assert_redirected_to new_market_sale_path(locale: :fr, ref: "blue-depths:1")
  end

  test "a sale slot bought with no copy chosen returns to the bare sale form" do
    sign_in(@player)

    buy(capacity: "sales", slot: 6)

    assert_redirected_to new_market_sale_path(locale: :fr)
  end

  test "a sale slot price changed after the confirmation was drawn is refused, nothing bought, and the new price drawn with the copy kept" do
    sign_in(@player)
    confirmation(capacity: "sales", slot: 6, locale: :en, ref: "blue-depths:1")
    drawn = css_select("input[name=settings_token]").sole["value"]
    newer = open_market!(first_opened_at: 1.day.ago, slot_price_sale_6: 700)

    assert_no_difference([ -> { capacity_slot_count }, -> { ledger_entry_count } ]) do
      buy(capacity: "sales", slot: 6, locale: :en, settings_token: drawn, ref: "blue-depths:1")
    end

    assert_response :unprocessable_content
    assert_includes frame.at_css(".purchase-confirmation__refusal").text, "The amounts changed while you were choosing."
    assert_equal newer.token, frame.at_css("input[name=settings_token]")["value"]
    assert_equal "blue-depths:1", frame.at_css("input[name=ref]")["value"]
    assert_equal "BUY · 700", frame.at_css("button[type=submit]").text.strip
    assert_equal 5, Game::Capacity.limit(@player, :sale)
  end

  test "a throttled sale slot purchase returns to its confirmation with the copy kept" do
    sign_in(@player)

    with_counting_rate_limit(SlotPurchasesController) { 11.times { buy(capacity: "sales", slot: 6, settings_token: "bad", ref: "blue-depths:1") } }

    assert_redirected_to new_slot_purchase_path(locale: :fr, capacity: "sales", slot: 6, ref: "blue-depths:1")
  end

  test "the eleventh post of a minute is throttled" do
    sign_in(@player)

    with_counting_rate_limit(SlotPurchasesController) { 11.times { buy(capacity: "decks", slot: 4, settings_token: "bad") } }

    assert_redirected_to new_slot_purchase_path(locale: :fr, capacity: "decks", slot: 4)
  end
end
