require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/market"
require_relative "../support/live_duels"
require_relative "../support/decks"
require_relative "../../app/domains/game/test/support/lanes_duels"

# The DUELS tab and the trades tab's two sub-tabs, at phone width: Duels lists the player's decks and opens their
# editor, the trades tab opens the sub-tab last used, a visitor keeps two tabs; on desktop, menus 03 to 05 and no sub-tab bar.
class DuelsTest < ApplicationSystemTestCase
  include SteamSignIn
  include MarketSettings
  include LiveDuels
  include Decks
  include LanesDuels

  PHONE = [ 390, 844 ].freeze

  setup do
    @player = accounts_players(:player)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def tab(name) = find(".tab-bar a.tab-bar__tab", text: name.upcase)

  test "on a phone, DUELS leads to My decks, where a deck opens its editor, which leads back to Duels" do
    first = Game::CreateDeck.new.call(player: @player, name: "Vieux briscards").value!
    Game::CreateDeck.new.call(player: @player, name: "Brouillon").value!
    sign_in(@player)
    resize_to(*PHONE)

    tab("Duels").click

    assert_current_path duels_path(locale: :en)
    assert_no_selector ".deck-row"
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=page]", text: "DUELS"
    find("a.duel-decks-link", text: "MY DECKS · 2 / 3").click

    assert_current_path decks_path(locale: :en)
    assert_selector "h2#duel-decks-heading", text: "2 / 3"
    assert_selector ".deck-row__name", count: 2
    assert_equal [ "VIEUX BRISCARDS", "BROUILLON" ], all(".deck-row__name").map(&:text)
    assert_selector "a.deck-new", text: "NEW DECK"
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=true]", text: "DUELS"

    find("a.deck-row", text: "VIEUX BRISCARDS").click

    assert_current_path deck_path(locale: :en, token: first.token)
    assert_selector ".top-bar__phone-back", text: "DUELS"
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=true]", text: "DUELS"
  end

  test "at phone and desktop widths, a live lanes duel is resumed from Duels, beside the practice entry" do
    befriended_with_decks
    duel = duel_of(:lanes)
    sign_in(@player)

    [ PHONE, [ 1440, 900 ] ].each do |width, height|
      resize_to(width, height)
      visit duels_path(locale: :en)
      assert_button "Practice against the bot"
      find(".duel-agenda a", text: "RESUME").click
      assert_current_path duel_path(token: duel.token, locale: :en)
      assert_selector "#duel-board"
    end
  end

  test "the deck list shows the game decks, a new deck is built, named, saved and deleted, and a fourth deck goes through the slot purchase" do
    open_market!(first_opened_at: 1.day.ago)
    ranked_cards(@player, 8)
    I18n.with_locale(:fr) { Game::CreateGameDecks.new.call(player: @player).value! }
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 1)
    sign_in(@player)

    visit duels_path(locale: :fr)
    assert_equal [ "LES STARS", "LES CULTES", "L'ÉQUILIBRÉ" ], all(".deck-row__name").map(&:text)
    assert_selector ".deck-row__note", text: "CRÉÉ PAR LE JEU", count: 3
    assert_selector ".deck-row__cost", text: "72 / 85 CRÉDITS", count: 3

    find("a.deck-new").click
    assert_selector ".deck-places__place:not([data-filled])", count: 12
    assert_no_selector "#delete-deck", visible: :all
    fill_in "Nom du deck", with: "Mon deck"
    find(".deck-entry__button", match: :first).click
    click_on "Ajouter"
    assert_selector ".deck-places__place[data-filled]", count: 1
    click_on "Enregistrer"

    assert_current_path duels_path(locale: :fr)
    assert_selector ".toast", text: "Deck enregistré."
    assert_selector ".deck-row__name", text: "MON DECK"
    find("a.deck-row", text: "MON DECK").click
    click_on "Supprimer le deck"
    within("#delete-deck") { click_on "Supprimer" }
    assert_current_path duels_path(locale: :fr)
    assert_no_selector ".deck-row__name", text: "MON DECK"

    Game::CapacitySlot.where(player_id: @player.id, kind: "deck").delete_all
    visit duels_path(locale: :fr)
    find("a.deck-new").click
    assert_selector "dialog#slot-purchase-dialog"
  end

  test "on a phone, the trades tab opens the market, listed first, then between friends once the player used it" do
    open_market!(first_opened_at: 1.day.ago)
    sign_in(@player)
    resize_to(*PHONE)

    tab("Trade").click

    assert_current_path market_path(locale: :en)
    assert_selector "nav.exchanges-tabs a.exchanges-tabs__tab[aria-current=page]", text: "MARKET"
    assert_equal [ "MARKET", "BETWEEN FRIENDS" ], all("nav.exchanges-tabs .exchanges-tabs__label").map(&:text)

    find("nav.exchanges-tabs a.exchanges-tabs__tab", text: "BETWEEN FRIENDS").click

    assert_current_path trades_path(locale: :en)
    assert_selector "nav.exchanges-tabs a.exchanges-tabs__tab[aria-current=page]", text: "BETWEEN FRIENDS"
    eventually("the trades heading should have the focus") { page.evaluate_script("document.activeElement.id") == "trades-heading" }
    eventually("between friends should be kept") { Game::ExchangesTab.call(@player) == "friends" }

    tab("Bridge").click
    assert_current_path home_path(locale: :en)
    tab("Trade").click

    assert_current_path trades_path(locale: :en)
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=page]", text: "TRADE"
  end

  test "on a phone, a visitor keeps two tabs and the market shows no sub-tab bar" do
    resize_to(*PHONE)

    visit library_cards_path(locale: :en)

    assert_selector ".tab-bar .tab-bar__label", count: 2
    assert_equal [ "HOME", "ALL CARDS" ], all(".tab-bar .tab-bar__label").map(&:text)

    visit market_path(locale: :en)
    assert_selector "h1"
    assert_no_selector "nav.exchanges-tabs"
    assert_no_selector ".tab-bar"
  end

  test "on desktop, the hub's menu reads 03 Trades, 04 Market and 05 Duels, and the market shows no sub-tab bar" do
    sign_in(@player)

    within(".hub-menu") do
      assert_selector "a.menu-item[aria-keyshortcuts='3'][href='/en/trades']", text: /03\s*TRADES/
      assert_selector "a.menu-item[aria-keyshortcuts='4'][href='/en/market']", text: /04\s*MARKET/
      assert_selector "a.menu-item[aria-keyshortcuts='5'][href='/en/duels']", text: /05\s*DUELS/
    end

    find(".hub-menu a.menu-item[href='/en/market']").click
    assert_current_path market_path(locale: :en)
    assert_no_selector "nav.exchanges-tabs"
  end
end
