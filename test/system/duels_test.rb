require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/market"
require_relative "../support/decks"
require_relative "../../app/domains/game/test/support/lanes_in_force"

# The journeys of the DUELS tab and of the trades tab's two sub-tabs: Duels leads to the player's decks and their
# editor, and the trades tab opens the sub-tab last used, which only a phone shows.
class DuelsTest < ApplicationSystemTestCase
  include SteamSignIn
  include MarketSettings
  include Decks
  include LanesInForce

  PHONE = [ 390, 844 ].freeze

  setup do
    @player = accounts_players(:player)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def tab(name) = find(".tab-bar a.tab-bar__tab", text: name.upcase)

  test "from the phone's DUELS tab to a deck, then a deck built, saved and deleted beside the game decks, and a fourth slot bought" do
    open_market!(first_opened_at: 1.day.ago)
    ranked_cards(@player, 8)
    I18n.with_locale(:fr) { Game::CreateGameDecks.new.call(player: @player).value! }
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 1)
    sign_in(@player)
    resize_to(*PHONE)

    tab("Duels").click
    assert_current_path duels_path(locale: :en)
    assert_no_selector ".deck-row"
    find("a.duel-decks-link", text: "MY DECKS").click
    assert_current_path decks_path(locale: :en)
    find("a.deck-row", text: "ATTAQUE").click
    assert_selector ".top-bar__phone-back", text: "DUELS"
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=true]", text: "DUELS"
    resize_to(*SCREEN_SIZE)

    visit duels_path(locale: :fr)
    assert_equal [ "ATTAQUE", "DÉFENSE", "ÉQUILIBRÉ" ], all(".deck-row__name").map(&:text)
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

    assert_selector ".top-bar .balance-link"
    page.execute_script("document.querySelector('nav.exchanges-tabs').dataset.stayed = 'yes'")

    find("nav.exchanges-tabs a.exchanges-tabs__tab", text: "BETWEEN FRIENDS").click

    assert_current_path trades_path(locale: :en)
    assert_selector "nav.exchanges-tabs[data-stayed=yes]"
    assert_selector ".top-bar__title", text: "TRADES"
    assert_no_selector ".top-bar .balance-link"
    assert_selector "nav.exchanges-tabs a.exchanges-tabs__tab[aria-current=page]", text: "BETWEEN FRIENDS"
    eventually("the trades heading should have the focus") { page.evaluate_script("document.activeElement.id") == "trades-heading" }
    eventually("between friends should be kept") { Game::ExchangesTab.call(@player) == "friends" }

    tab("Bridge").click
    assert_current_path home_path(locale: :en)
    tab("Trade").click

    assert_current_path trades_path(locale: :en)
    assert_selector ".tab-bar a.tab-bar__tab[aria-current=page]", text: "TRADE"

    resize_to(*SCREEN_SIZE)
    visit market_path(locale: :en)
    assert_no_selector "nav.exchanges-tabs"
  end
end
