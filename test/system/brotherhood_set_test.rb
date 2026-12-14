require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_sets"
require_relative "../../app/domains/game/test/support/discoveries"

# A set judged by the Brotherhood, open to a visitor: its filters narrow it
# under an unchanged header, and a card opened from it leads back to it.
class BrotherhoodSetTest < ApplicationSystemTestCase
  include CatalogSeeds
  include GameSets
  include Discoveries

  test "a visitor narrows a Brotherhood set to its cards to discover, clears it, and opens a found card whose back leads to the set" do
    season, cards = published_cards(6)
    insert_theme(cards, key: "roguelike", season:)
    forget_discoveries!
    lea = accounts_players(:player)
    lea.update_columns(persona_name: "Léa", visibility: "public")
    discoveries!(lea, cards.first, at: 1.hour.ago)
    set_path = brotherhood_set_path(locale: :en, kind: "theme", key: "roguelike")

    visit set_path
    assert_selector "#set-album-heading:focus"
    assert_selector ".brotherhood-set__grid > li", count: 6, visible: :all
    assert_selector ".grand-inventory-slot__pioneer", text: "Léa", visible: :all
    header = find(".set-album__header").text

    find(".filters__summary").click
    find(".filter-chip__text", text: /\ATo discover\z/i).click
    assert_selector ".brotherhood-set__grid > li", count: 5, visible: :all
    assert_no_selector ".brotherhood-set__grid .card:not(.card--not-owned)", visible: :all
    assert_selector "[data-group=state] .filter-chip__box[value=missing]:focus", visible: :all
    assert_equal header, find(".set-album__header").text

    execute_script("document.querySelector('.set-album__header').dataset.kept = ''")
    find(".filters__clear").click
    assert_selector ".brotherhood-set__grid > li", count: 6, visible: :all
    assert_selector "[data-group=state] .filter-chip__box[value=all]:checked", visible: :all
    assert_no_selector ".filters__clear", visible: true
    eventually("the address should drop the state") { !current_url.include?("missing") }
    assert_selector ".set-album__header[data-kept]"

    find(".brotherhood-set__grid > li:first-child a.card-link").click
    assert_selector "a.top-bar__phone-back[href='#{set_path}']", text: /The Brotherhood/i, visible: :all
  end

  def grid_top = evaluate_script("Math.round(document.querySelector('.brotherhood-set__grid').getBoundingClientRect().top)")

  test "a page of the set swaps the grid in place, bringing its top back only once it has gone above the screen" do
    season, cards = published_cards(70)
    insert_theme(cards, key: "roguelike", season:)
    resize_to(1280, 700)
    visit brotherhood_set_path(locale: :en, kind: "theme", key: "roguelike")
    assert_selector ".brotherhood-set__grid > li", count: 60, visible: :all
    execute_script("document.querySelector('.set-album__header').dataset.kept = ''")

    execute_script("document.querySelector('.collection-pages').scrollIntoView({ block: 'end' })")
    eventually("the grid top should go above the screen") { grid_top.negative? }
    find(".collection-pages a[rel=next]").click

    assert_selector ".brotherhood-set__grid > li", count: 10, visible: :all
    eventually("the address should advance to page 2") { current_url.include?("page=2") }
    eventually("the grid top should come back into view") { grid_top.between?(0, evaluate_script("window.innerHeight") - 1) }
    assert_selector ".set-album__header[data-kept]"

    execute_script("window.scrollTo(0, 40)")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == 40 }
    execute_script("document.querySelector('.collection-pages a[rel=prev]').click()")

    assert_selector ".brotherhood-set__grid > li", count: 60, visible: :all
    eventually("the address should go back to page 1") { current_url.include?("page=1") }
    assert_equal 40, evaluate_script("window.scrollY")
    assert_selector ".set-album__header[data-kept]"
  end
end
