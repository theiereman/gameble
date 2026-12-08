require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_orders"

class MarketConfierWantedSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketOrders
  include MarketSettings

  setup do
    @camille = accounts_players(:player)
    @buyer = accounts_players(:administrator)
    @seeker = accounts_players(:moderator)
    @rare = catalog_card_seasons(:rare_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @common = catalog_card_seasons(:common_card_one)
    Game::Market::Settings.delete_all
    open_market!(first_opened_at: 1.day.ago)
    [ @rare, @uncommon, @epic ].each { hold(@camille, it.id) }
    hold(@camille, @common.id, 2)
    fund!(@camille, 1_000)
    fund!(@buyer, 10_000)
    @order = order!(@buyer, @epic, 900)
    Game::Market::RebuildWanted.new.call(player: @buyer).value!
    Game::Market::Wanted.insert_all([ @rare, @uncommon ].map { { player_id: @seeker.id, card_id: it.card_id, reason: "goal", rarities: nil } })
    Game::Market::EditionPrice.create!(card_season_id: @epic.id, average: 950, sales_used: 5)
    sign_in_browser(@camille.steam_id)
  end

  def cell(card_season) = find(".entrust-cell[data-ref='#{card_season.card.slug}:#{card_season.season.number}']")

  def tick(card_season) = cell(card_season).find(".entrust-cell__toggle").click

  def line(card_season) = find(".wanted-line[data-ref='#{card_season.card.slug}:#{card_season.season.number}']")

  def deposited(card_season) = Game::Market::ArchiveDeposit.find_by(player_id: @camille.id, card_season_id: card_season.id)&.quantity.to_i

  def assert_dock_now(figure)
    assert_selector ".wanted-dock [data-wanted-dock-target=now] .picoin-amount__figure", text: /\A#{figure}\z/
  end

  def open_entrust
    visit new_market_entrustment_path(locale: :en)
    find(".copy-filters .filter-chip__text", text: "2+").click
    assert_selector ".entrust-cell", count: 4
  end

  test "Camille entrusts her spare copies and a wanted Uncommon at once, then lists and entrusts the wanted ones the market sells in one validation" do
    open_entrust
    [ @rare, @uncommon, @epic, @common ].each { tick(it) }
    cell(@common).find(".stepper__button--more").click

    assert_selector ".entrust-grid__step", text: /\AStep 1 of 2\z/i
    assert_selector ".entrust-recap__set-apart-heading", text: "PLAYERS WANT YOUR CARDS"
    assert_selector ".entrust-recap__set-apart-line", count: 2
    click_on "Validate (5)"

    assert_selector ".wanted-strip__step", text: /\AStep 2 of 2\z/i
    assert_selector ".wanted-strip__first", text: "The 3 other copies are already entrusted: 40 PiCoins minted."
    assert_selector "#market-wanted-heading:focus"
    assert_selector ".wanted-line", count: 2
    within(line(@epic)) do
      assert_selector "input[type=radio][name$='[choice]']", count: 2, visible: :all
      assert_selector "input[value=auction]:checked", visible: :all
      assert_selector :field, name: /starting_price/, with: "900"
    end
    within(line(@rare)) { assert_selector "input[value=auction]:checked", visible: :all }
    assert_dock_now "0"
    assert_selector ".wanted-dock__all button", text: /ENTRUST ALL ANYWAY · 200/i

    within(line(@epic)) { find("input[name$='[starting_price]']").set("5000") }
    within(line(@rare)) { find("label", text: "ENTRUST").click }
    assert_dock_now "50"
    click_on "VALIDATE THE 2 CHOICES"

    assert_text "Your 2 choices are applied"
    assert_current_path market_path(locale: :en)
    assert_equal [ @epic.id ], Game::Market::Listing.where(seller: @camille, status: "open").pluck(:card_season_id)
    assert_equal [ 1, 1, 2, "open" ], [ deposited(@rare), deposited(@uncommon), deposited(@common), @order.reload.status ]
  end

  test "Enter in a starting price keeps the table and entrusts nothing" do
    open_entrust
    tick(@epic)
    click_on "Validate (1)"

    assert_selector ".wanted-strip__step", text: /\AStep 2 of 2\z/i
    within(line(@epic)) do
      find("label", text: "AUCTION").click
      find("input[name$='[starting_price]']").set("5000").send_keys(:enter)
    end

    assert_selector ".wanted-strip__step", text: /\AStep 2 of 2\z/i
    assert_selector ".wanted-dock__all button", text: /ENTRUST ALL ANYWAY/i
    assert_equal 0, deposited(@epic)
    assert_equal 0, Game::Market::Listing.where(seller: @camille).count
  end

  test "entrusting everything anyway asks first, a cancel changes nothing and the confirmation goes back to the market" do
    open_entrust
    tick(@epic)
    click_on "Validate (1)"
    assert_selector ".wanted-strip__step", text: /\AStep 2 of 2\z/i

    click_on "ENTRUST ALL ANYWAY"
    within "dialog#wanted-all-dialog[open]" do
      assert_selector ".modal__title", text: /entrust all anyway\?/i
      assert_selector "button[type=submit]", text: /ENTRUST ALL ANYWAY · 150/i
      click_on "Cancel"
    end
    assert_no_selector "dialog[open]"
    assert_equal 0, deposited(@epic)

    click_on "ENTRUST ALL ANYWAY"
    within("dialog#wanted-all-dialog[open]") { find("button[type=submit]").click }
    assert_current_path market_path(locale: :en)
    assert_text "minted"
    assert_equal [ 1, "open" ], [ deposited(@epic), @order.reload.status ]
  end
end
