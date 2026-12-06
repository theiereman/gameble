require "application_system_test_case"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/steam_sign_in"

class MarketFiltersSystemTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include MarketListings
  include MarketSettings
  include SteamSignIn

  setup do
    open_market!(first_opened_at: 1.day.ago)
    seller = accounts_players(:player)
    listing!(seller:, card_season: catalog_card_seasons(:common_card_one), starting_price: 1_300)
    listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), starting_price: 9_000)
    listing!(seller:, card_season: catalog_card_seasons(:portal_one), starting_price: 25_000)
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end

  def pastille(group) = "a.filter-row__pastille[href='#filters-#{group}']"

  def filter_sheet(group) = "dialog#filters-#{group}"

  def open_filter_sheet(group)
    find(pastille(group)).click
    assert_selector filter_sheet(group), visible: true
    wait_for_dialog_to_finish_opening(filter_sheet(group))
  end

  def close_filter_sheet(group)
    assert_no_selector "turbo-frame#collection-results[busy]", visible: :all
    within(filter_sheet(group)) { find("button.modal__close").click }
    assert_no_selector filter_sheet(group), visible: true
  end

  test "a visitor searches, filters by rarity, season and price, sorts and reads the empty line" do
    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 3

    fill_in "q", with: "blue"
    find("#market-search").send_keys(:enter)
    assert_selector ".listing-tile", count: 1
    assert_selector ".listing-tile a[aria-label^='Blue Depths']"

    visit market_path(locale: :en)
    open_filter_sheet(:rarity)
    within(filter_sheet(:rarity)) { find(".filter-chip", text: /\Arare\z/i).click }
    assert_current_path(/rarity%5B%5D=rare/)
    assert_selector ".listing-tile", count: 1
    assert_selector "#{filter_sheet(:rarity)} p.filter-sheet__status", text: "1 listing"
    close_filter_sheet(:rarity)
    assert_selector "#{pastille(:rarity)} .filter-row__count", text: "1"

    open_filter_sheet(:more)
    within(filter_sheet(:more)) { find(".filter-chip", text: /season 1/i).click }
    assert_current_path(/season%5B%5D=1/)
    assert_selector ".listing-tile", count: 1, visible: :all
    assert_selector "#{filter_sheet(:more)} p.filter-sheet__status", text: "1 listing"
    close_filter_sheet(:more)

    open_filter_sheet(:price)
    within(filter_sheet(:price)) do
      fill_in "max_price", with: "10000"
      find_field("max_price").send_keys(:tab)
    end
    assert_current_path(/max_price=10%2C000/)
    assert_selector ".listing-tile", count: 1, visible: :all
    assert_selector "#{filter_sheet(:price)} p.filter-sheet__status", text: "1 listing"
    close_filter_sheet(:price)

    choose_sort "Price, low to high"
    assert_selector ".sort__current", text: /\APrice, low to high\z/i
    assert_selector ".listing-tile", count: 1
    assert_field "max_price", with: "10,000", visible: :all

    open_filter_sheet(:price)
    within(filter_sheet(:price)) do
      fill_in "max_price", with: "100"
      find_field("max_price").send_keys(:tab)
    end
    assert_selector ".market-screen__empty", text: "No listings match these filters.", visible: :all
    assert_no_selector ".listing-tile"
  end

  test "a player hides their own sales, keeps them hidden through a sort, and shows them again" do
    listing!(seller: accounts_players(:moderator), card_season: catalog_card_seasons(:uncommon_card_one), starting_price: 3_400)
    sign_in_through_the_site(accounts_players(:player))

    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 4

    open_filter_sheet(:more)
    find(".market-filters__mine", text: /hide my sales/i).click
    assert_selector ".listing-tile", count: 1
    assert_checked_field "hide_mine", visible: :all
    close_filter_sheet(:more)
    assert_selector "#{pastille(:more)} .filter-row__count", text: "1"

    choose_sort "Price, low to high"
    assert_selector ".sort__current", text: /\APrice, low to high\z/i
    assert_selector ".listing-tile", count: 1

    open_filter_sheet(:more)
    find(".market-filters__mine", text: /hide my sales/i).click
    assert_selector ".listing-tile", count: 4
  end

  test "a player keeps the cards their goals miss, sees which they own, and shows every listing again" do
    buyer = accounts_players(:moderator)
    set_id = Catalog::Set.insert_all!([ { season_id: catalog_seasons(:one).id, kind: "theme", key: "roguelike", params: { "theme" => "roguelike" } } ],
      returning: :id).rows.flatten.sole
    members = %i[common_card_one rare_card_one].map { catalog_card_seasons(it).id }
    Catalog::SetMembership.insert_all!(members.each_with_index.map { |id, index| { set_id:, card_season_id: id, position: index + 1 } })
    Game::Holding.create!(player_id: buyer.id, card_season_id: members.last, quantity: 1)
    perform_enqueued_jobs(only: Game::Market::RefreshWantedJob) { Game::AddGoal.new.call(player: buyer, kind: "theme", key: "roguelike").value! }
    sign_in_through_the_site(buyer)

    visit market_path(locale: :en)
    assert_selector ".listing-tile__mark--owned", text: /owned ×1/i
    assert_selector ".listing-tile__mark--wanted", count: 1

    open_filter_sheet(:more)
    find(".market-filters__wanted", text: /wanted cards 1/i).click
    assert_selector ".listing-tile", count: 1
    assert_selector ".listing-tile a[aria-label$=', wanted']"
    assert_checked_field "wanted", visible: :all

    find(".market-filters__wanted", text: /wanted cards/i).click
    assert_selector ".listing-tile", count: 3
  end
end
