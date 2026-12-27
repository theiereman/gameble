require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/discoveries"

# La Confrérie's Inventory tab: the Sets and Pioneers tiles sit side by side
# on a desktop and stack on a phone, a scope chip re-reads the screen and
# keeps the focus, the grid narrows to the cards still to discover, and a
# card opens its detail whose back returns to the screen. The Org chart
# tab lays the services out side by side on a desktop and stacks them on a
# phone, and a member's row opens their service star in place.
class GrandInventoryTest < ApplicationSystemTestCase
  include ActiveTitles
  include GameSets
  include SteamSignIn
  include CatalogSets
  include Discoveries

  setup do
    @player = accounts_players(:player)
    game_first_discoveries(:legendary_card_one).destroy!
    game_first_discoveries(:rare_card_one).update!(player_id: @player.id, discovered_at: Time.current)
    mock_steam_sign_in(@player.steam_id)
  end

  def assert_focused(selector)
    eventually("the focus is not on #{selector}") { evaluate_script("document.activeElement?.matches(#{selector.to_json})") }
  end

  def open_state_sheet
    find("a.filter-row__pastille[href='#filters-state']").click
    eventually("the state sheet should be a modal dialog") { evaluate_script("document.querySelector('dialog#filters-state').matches(':modal')") }
    wait_for_dialog_to_finish_opening("dialog#filters-state")
  end

  def rects(selector)
    evaluate_script("[...document.querySelectorAll(#{selector.to_json})].map((node) => " \
      "{ const box = node.getBoundingClientRect(); return { top: Math.round(box.top), bottom: Math.round(box.bottom), left: Math.round(box.left) } })")
  end

  test "a player reads the tiles side by side, chooses this week then the current season, narrows the grid, opens a card and comes back; on a phone everything stacks" do
    sign_in_browser
    visit grand_inventory_path(locale: :en)

    assert_selector ".brotherhood-week .brotherhood-week__figure", count: 5
    assert_selector "nav.tabs .tabs__tab--current", text: /\AInventory\z/i
    assert_selector ".grand-inventory__found", text: "4"
    assert_selector "#collection-slots li:first-child .grand-inventory-slot__badge", text: "YOU"

    sets, pioneers = rects(".grand-inventory__tiles > a")
    assert_equal [ sets["top"], sets["bottom"] ], [ pioneers["top"], pioneers["bottom"] ]
    assert_operator pioneers["left"], :>, sets["left"]
    assert_equal rects(".grand-inventory__set-module").last["bottom"], rects(".grand-inventory__pioneer-row").last["bottom"]
    assert_operator rects("#grand-inventory-cards").sole["top"], :>, sets["bottom"]

    find("[role=group] button", text: /\AThis week\z/i).click
    assert_selector "[role=group] button[aria-pressed=true]", text: /\AThis week\z/i
    assert_selector "[data-grand-inventory-target=status]", text: "This week: 1 card discovered of 5", visible: :all
    assert_focused "[role=group] button[aria-pressed=true]"
    eventually("the address should keep the week") { current_url.include?("seasons=week") }

    chip = find("[role=group] button", text: /\ACurrent season\z/i)
    chip.click
    assert_selector "[role=group] button[aria-pressed=true]", text: /\ACurrent season\z/i
    assert_selector "[data-grand-inventory-target=status]", text: "Current season: 4 cards discovered of 5", visible: :all
    assert_focused "[role=group] button[aria-pressed=true]"
    eventually("the address should keep the scope") { current_url.include?("seasons=current") }

    open_state_sheet
    within("dialog#filters-state") { find(".filter-chip__text", text: /\ATo discover\z/i).click }
    assert_selector ".collection-grid > li", count: 1
    within("dialog#filters-state") { find("button.modal__close").click }

    find("#collection-slots .card-link[aria-label='Golden Crown, 1998, Legendary, to discover']").click
    assert_selector "dialog#card-window-dialog[open] .card-detail h2", text: "Golden Crown"
    find(".card-window__close").click
    assert_no_selector "dialog#card-window-dialog[open]"
    assert_selector "[role=group] button[aria-pressed=true]", text: /\ACurrent season\z/i

    resize_to(390, 844)
    stack = ".grand-inventory__head, .grand-inventory__sets-tile, .grand-inventory__pioneers-tile, #grand-inventory-cards"
    eventually("the head, Sets, Pioneers and Cards should stack") { rects(stack).each_cons(2).all? { |above, below| below["top"] >= above["bottom"] } }
    assert_equal 4, rects(stack).size
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the phone screen should not scroll sideways"
  end

  def tops(selector) = evaluate_script("[...document.querySelectorAll(#{selector.to_json})].map((node) => Math.round(node.getBoundingClientRect().top))")

  test "a rarity of the head narrows the grid in place, keeping the scroll" do
    resize_to(1280, 560)
    visit grand_inventory_path(locale: :en)
    execute_script("window.scrollTo(0, 120)")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == 120 }

    find(".grand-inventory__rarity--epic").click

    eventually("the address should keep the rarity") { current_url.include?("rarity") }
    assert_selector "#collection-slots li", count: 1
    assert_equal 120, evaluate_script("window.scrollY")
  end

  test "a scope chip half scrolled away re-reads the inventory in place, keeping the scroll" do
    resize_to(1280, 560)
    visit grand_inventory_path(locale: :en)
    half_hidden = evaluate_script("Math.round(document.querySelector('.grand-inventory__scope-keys').getBoundingClientRect().top + scrollY + 8)")
    execute_script("window.scrollTo(0, #{half_hidden})")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == half_hidden }
    execute_script("document.querySelector('.brotherhood-week').dataset.kept = ''")

    find("[role=group] button", text: /\AThis week\z/i).click

    eventually("the address should keep the week") { current_url.include?("seasons=week") }
    assert_selector "[data-grand-inventory-target=status]", text: /\AThis week:/, visible: :all
    assert_selector ".brotherhood-week[data-kept]"
    assert_equal half_hidden, evaluate_script("window.scrollY")
  end

  test "on the sets page, a scope option half scrolled away re-reads the sets in place, keeping the scroll, the search and the focus; on a phone it all stacks" do
    season, cards = published_cards(2)
    discover!(@player, cards[0], 1.hour.ago)
    35.times do |index|
      key = format("studio-%02d", index)
      insert_set([ cards[index % 2] ], {}, kind: "studio", key:, params: { "studio" => key }, season:)
    end
    resize_to(1280, 560)
    visit grand_inventory_sets_path(locale: :en, q: "studio")
    assert_selector ".grand-inventory-sets__module", count: 30
    half_hidden = evaluate_script("Math.round(document.querySelector('#grand-inventory-sets-scopes').getBoundingClientRect().top + scrollY + 8)")
    execute_script("window.scrollTo(0, #{half_hidden})")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == half_hidden }
    execute_script("document.querySelector('.grand-inventory-sets').dataset.kept = ''")

    find("#grand-inventory-sets-scopes button", text: /\AThis week\z/i).click

    assert_selector "#grand-inventory-sets-scopes button[aria-pressed=true]", text: /\AThis week\z/i
    eventually("the address should keep the week and the search") { current_url.include?("seasons=week") && current_url.include?("q=studio") }
    assert_focused "#grand-inventory-sets-scopes button[aria-pressed=true]"
    assert_selector ".grand-inventory-sets[data-kept]"
    assert_equal half_hidden, evaluate_script("window.scrollY")

    resize_to(390, 844)
    stack = "#grand-inventory-sets-scopes, #grand-inventory-sets-search, .grand-inventory-sets__panel"
    key_side = 6
    eventually("the switch, the search and the panel should stack, the search over the side of the switch's keys") do
      rects(stack).each_cons(2).all? { |above, below| below["top"] >= above["bottom"] - key_side }
    end
    assert_equal 1, rects(".grand-inventory-sets__module").map { it["left"] }.uniq.size
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the phone screen should not scroll sideways"
  end

  test "a tab of the screen swaps in place below the week header, keeping the scroll" do
    resize_to(1280, 480)
    visit grand_inventory_path(locale: :en, tab: "chart")
    assert_selector ".org-service", count: 5
    execute_script("window.scrollTo(0, 40)")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == 40 }
    execute_script("document.querySelector('.brotherhood-week').dataset.kept = ''")

    find("nav.tabs a.tabs__tab", text: /\AInventory\z/i).click

    assert_selector "nav.tabs .tabs__tab--current[aria-current=page]", text: /\AInventory\z/i
    assert_focused "nav.tabs .tabs__tab--current"
    assert_selector "#collection-slots"
    eventually("the address should drop the tab") { !current_url.include?("tab=") }
    assert_selector ".brotherhood-week[data-kept]"
    assert_equal 40, evaluate_script("window.scrollY")
  end

  test "the Org chart sets the Committee over five service columns on a desktop, stacks them on a phone, and a row opens the member's star" do
    wear_post(@player, service: "archives", grade: 3)
    sign_in_browser
    visit grand_inventory_path(locale: :en, tab: "chart")

    assert_selector ".org-place__title", text: "Archivist"
    assert_selector ".org-service", count: 5
    assert_equal 1, tops(".org-seat").uniq.size
    assert_equal 1, tops(".org-service").uniq.size
    assert_operator tops(".org-service").first, :>, tops(".org-seat").first

    resize_to(390, 844)
    eventually("the service panels should stack") { tops(".org-service").each_cons(2).all? { |above, below| below > above } }
    assert_operator tops(".org-service").first, :>, tops(".org-seat").last

    find("a.org-member--me").click
    assert_selector "dialog#service-star-sheet", visible: true
    within("dialog#service-star-sheet") { assert_selector ".service-star__heading", text: "Archivist" }
  end
end
