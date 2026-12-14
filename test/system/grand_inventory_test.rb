require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"

# La Confrérie's Inventory tab: the scope chip re-reads the screen and keeps
# the focus, the grid narrows to the cards still to discover, a card opens its
# detail whose back returns to the screen, and on a phone each choice of the
# switch shows its view and takes the focus to its heading. The Org chart
# tab lays the services out side by side on a desktop and stacks them on a
# phone, and a member's row opens their service star in place.
class GrandInventoryTest < ApplicationSystemTestCase
  include ActiveTitles
  include GameSets
  include SteamSignIn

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

  test "a player switches to the current season, narrows the grid to the cards to discover, opens one and comes back; on a phone the tabs switch views" do
    sign_in_browser
    visit grand_inventory_path(locale: :en)

    assert_selector ".brotherhood-week .brotherhood-week__figure", count: 5
    assert_selector "nav.tabs .tabs__tab--current", text: /\AInventory\z/i
    assert_selector ".grand-inventory__found", text: "4"
    assert_selector "#collection-slots li:first-child .grand-inventory-slot__badge", text: "YOU"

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
    back = find(".top-bar__phone-back", visible: :all)
    assert_equal "The Brotherhood", back.text(:all).squish
    visit back[:href]
    assert_selector "[role=group] button[aria-pressed=true]", text: /\ACurrent season\z/i

    resize_to(390, 844)
    find("nav.grand-inventory__switch a.segmented__option", text: /\ASets\z/i).click
    assert_selector "nav.grand-inventory__switch [aria-current=true]", text: /\ASets\z/i
    assert_focused "#grand-inventory-sets-heading"
    assert_selector ".grand-inventory__sets-all", visible: true
    assert_no_selector "#collection-slots", visible: true

    find("nav.grand-inventory__switch a.segmented__option", text: /\APioneers\z/i).click
    assert_selector "nav.grand-inventory__switch [aria-current=true]", text: /\APioneers\z/i
    assert_selector ".pioneer-boards", visible: true
    assert_no_selector ".grand-inventory__sets", visible: true
    assert_no_selector "#collection-slots", visible: true
  end

  def tops(selector) = evaluate_script("[...document.querySelectorAll(#{selector.to_json})].map((node) => Math.round(node.getBoundingClientRect().top))")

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
