require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/market/test/support/market_listings"
require_relative "../../app/domains/market/test/support/market_wallets"

class MarketListingSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketSettings
  include MarketListings
  include MarketWallets
  include SeasonRecords
  include CardSeasons

  setup do
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    delete_market_settings!
    @settings = open_market!(first_opened_at: 1.day.ago)
    mint!(@player, 20, settings: @settings)
    hold(@player, @rare.id, 1)
  end

  def sign_in_through_the_site
    sign_in_browser(@player.steam_id)
  end

  test "a start under the minimum is refused inline and the amount stays, then the player lists a copy from the card detail at 24 H, stays on the sale screen, opens the Annonce and finds it on the market" do
    sign_in_through_the_site

    visit new_market_card_sale_path(locale: :en, slug: @rare.card.slug)
    fill_in "sale-start", with: "70"
    click_on "PUT UP FOR SALE"

    assert_selector "#sale-start-error", text: "At least 78 for a rare."
    assert_selector "#sale-start[aria-invalid=true]"
    assert_field "sale-start", with: "70"
    assert_equal 0, listing_count

    visit card_path(locale: :en, slug: @rare.card.slug)
    click_on "Put up for sale"

    assert_selector ".sale-cell[aria-selected=true]"
    assert_selector "input[name=duration_hours][value='24']:checked", visible: :all
    fill_in "sale-start", with: "100"
    assert_selector ".sale-line--received .picoin-amount__figure", text: "90"
    assert_selector ".sale-line:nth-child(2) .picoin-amount__figure", text: "10"
    find("#sale-start").send_keys(:enter)
    assert_selector "input[name=duration_hours][value='24']:focus", visible: :all
    assert_equal 0, listing_count

    click_on "PUT UP FOR SALE"

    assert_selector ".market-sale__listed", text: "is up for sale"
    assert_equal 1, listing_count
    click_on "View the sale"

    assert_selector "#market-listing-heading:focus"
    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 1
  end

  test "on a phone a tapped card opens its price and duration in a sheet over the grid, and the sale made there is announced on the screen" do
    editions_of(@rare, 24, @player)
    resize_to 390, 844
    sign_in_through_the_site
    visit new_market_sale_path(locale: :en)
    assert_selector "form#listing-form[data-layout=phone]"
    assert_no_selector "#sale-sheet", visible: true

    cell = all(".sale-cell", minimum: 20)[14]
    cell.click
    wait_for_dialog_to_finish_opening("#sale-sheet[open]")
    assert_selector "#sale-start:focus"
    find("#sale-start").send_keys(:escape)
    assert_no_selector "#sale-sheet", visible: true
    assert_selector ".sale-cell--chosen:focus"

    cell.click
    wait_for_dialog_to_finish_opening("#sale-sheet[open]")
    within("#sale-sheet") do
      fill_in "sale-start", with: "100"
      click_on "PUT UP FOR SALE"
    end

    assert_selector ".market-sale__listed:focus", text: "is up for sale"
    assert_no_selector "#sale-sheet", visible: true
    assert_equal 1, listing_count
    eventually("the announcement should be under the top bar, on the screen") do
      evaluate_script("(() => { const box = document.querySelector('.market-sale__listed').getBoundingClientRect(); return box.top >= document.querySelector('.top-bar').getBoundingClientRect().bottom && box.bottom <= innerHeight })()")
    end
  end

  def editions_of(card_season, count, player)
    seasons = published_seasons!(2..count + 1)
    rows = seasons.each_with_index.map { |season_id, index| { card_id: card_season.card_id, season_id:, prestige_score: 0.5, rating: 50, rarity: card_season.rarity, number: index + 1 } }
    insert_card_seasons!(rows).each { hold(player, it, 1) }
  end

  test "hiding one's own sales sits in the filter row on a wide screen and at the top of More on a phone" do
    sign_in_through_the_site
    visit market_path(locale: :en)

    find(".filter-row .market-filters__mine", text: /hide my sales/i).click
    assert_checked_field "hide_mine", visible: :all

    resize_to 360, 780
    assert_no_selector ".filter-row .market-filters__mine"
    find(".filter-row__pastille", text: /more/i).click
    wait_for_dialog_to_finish_opening("dialog[open]")
    within(".market-filters__sheet-toggles") { find(".market-filters__mine", text: /hide my sales/i).click }
    assert_unchecked_field "hide_mine", visible: :all
  end
end
