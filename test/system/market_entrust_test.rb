require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/catalog/test/support/card_seasons"

class MarketEntrustSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketSettings
  include SeasonRecords
  include CardSeasons

  setup do
    @player = accounts_players(:player)
    @common = catalog_card_seasons(:common_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    delete_market_settings!
  end

  def sign_in_through_the_site
    sign_in_browser(@player.steam_id)
  end

  def cell(card_season) = find(".entrust-cell[data-ref='#{card_season.card.slug}:#{card_season.season.number}']")

  def tick(card_season) = cell(card_season).find(".entrust-cell__toggle").click

  def show_single_copies = find(".copy-filters .filter-chip__text", text: "2+").click

  test "validating stays on the screen: the result shows the minted amount, the grid and gauge follow, and the player entrusts again" do
    open_market!
    hold(@player, @common.id, 3)
    hold(@player, @rare.id, 3)
    sign_in_through_the_site

    visit new_market_entrustment_path(locale: :en)
    tick(@common)
    click_on "Validate (1)"

    assert_selector ".entrust-result__minted .picoin-amount__figure", text: "10"
    assert_selector "#entrust-result-heading:focus"
    assert_selector ".entrust-cell[data-ref*='#{@common.card.slug}'] .entrust-cell__free", text: "2 free copies"
    assert_no_selector ".entrust-cell--picked"
    assert_selector ".entrust-recap__cap-text", text: "10 of 12,000 today"
    assert_selector ".entrust-recap__cap .gauge:not([data-growing])"
    assert_current_path new_market_entrustment_path(locale: :en)

    tick(@rare)
    assert_no_selector ".entrust-result"
    click_on "Validate (1)"

    assert_selector ".entrust-result__minted .picoin-amount__figure", text: "50"
    assert_selector ".entrust-recap__cap-text", text: "60 of 12,000 today"
    assert_equal 2, copies_of(@player, @common.id)
    assert_equal 2, copies_of(@player, @rare.id)
  end

  test "on a phone Confier ticks in two columns, sets copies in the sheet and validates from it" do
    open_market!
    hold(@player, @common.id, 2)
    hold(@player, @rare.id, 1)
    sign_in_through_the_site
    resize_to 390, 844

    visit new_market_entrustment_path(locale: :en)
    assert_selector "form#entrust[data-layout=phone]"
    assert_no_selector ".entrust-cell .stepper", visible: :visible
    assert_equal 2, find(".entrust-grid__list").style("grid-template-columns")["grid-template-columns"].split.size
    show_single_copies
    assert_selector ".entrust-cell[data-ref='#{@rare.card.slug}:#{@rare.season.number}']"
    assert_no_selector "turbo-frame#entrust-results[busy]"
    tick(@common)
    assert_selector ".entrust-bar .entrust-bar__count", text: "1 copy"
    tick(@rare)
    assert_selector ".entrust-bar .entrust-bar__count", text: "2 copies"
    assert_selector ".entrust-bar .picoin-amount__figure", text: "60"

    click_on "Entrust"
    assert_selector "dialog#entrust-recap-sheet[open] .entrust-recap__line", count: 2
    eventually("the sheet should be done rising") { evaluate_script("document.querySelector('#entrust-recap-sheet').getAnimations({ subtree: true }).length === 0") }
    stepper = find("dialog[open] .entrust-recap__line .stepper__button--more")
    assert_operator stepper.native.size.width, :>=, 44
    stepper.click
    assert_selector "dialog[open] .entrust-recap__total .picoin-amount__figure", text: "70"
    assert_selector ".entrust-bar .picoin-amount__figure", text: "70", visible: :all

    within("dialog[open]") { click_on "Validate (3)" }

    assert_no_selector "dialog[open]"
    assert_selector ".entrust-result__minted .picoin-amount__figure", text: "70"
    assert_selector ".market-entrust__notice", text: "No card to entrust."
    assert_equal 0, Game::HoldingFacts.call.where(player_id: @player.id).sum(:quantity)
  end

  def editions_of(card_season, count)
    seasons = published_seasons!(2..count + 1)
    rows = seasons.each_with_index.map { |season_id, index| { card_id: card_season.card_id, season_id:, prestige_score: 0.5, rating: 50, rarity: card_season.rarity, number: index + 1 } }
    insert_card_seasons!(rows).each { hold(@player, it, 2) }
  end

  test "the recap dock rests at the same height with no card, at the top of a long grid and at its end, on a wide screen and on a phone" do
    open_market!
    editions_of(@common, 30)
    sign_in_through_the_site

    [ [ 1280, 900 ], [ 390, 844 ] ].each do |size|
      resize_to(*size)
      visit new_market_entrustment_path(locale: :en, filter: { query: "zzzz" })
      assert_text "No edition matches these filters."
      with_no_card = dock_height
      visit new_market_entrustment_path(locale: :en)
      assert_selector ".entrust-cell", minimum: 20
      at_the_top = dock_height
      execute_script("window.scrollTo(0, document.documentElement.scrollHeight)")

      eventually("the dock should not move at #{size}") { [ with_no_card, at_the_top ].uniq == [ dock_height ] }
    end
  end

  def dock_height
    evaluate_script("Math.round(window.innerHeight - document.querySelector('.market-entrust__dock').getBoundingClientRect().bottom)")
  end

  test "the recap dock draws over the stepper of a ticked card scrolled under it" do
    open_market!
    editions_of(@common, 30)
    sign_in_through_the_site

    visit new_market_entrustment_path(locale: :en)
    find_all(".entrust-cell__toggle").last.click
    assert_selector ".entrust-cell--picked .stepper", visible: :visible
    under_the_dock = evaluate_script(<<~JS)
      (() => {
        const stepper = document.querySelector(".entrust-cell--picked .stepper")
        const dock = document.querySelector(".market-entrust__dock")
        window.scrollBy(0, stepper.getBoundingClientRect().top - dock.getBoundingClientRect().top - 4)
        const box = stepper.getBoundingClientRect()
        return document.elementFromPoint(box.left + box.width / 2, box.top + box.height / 2)?.closest(".market-entrust__dock") !== null
      })()
    JS
    assert under_the_dock
  end
end
