require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/player_game_rows"

# The Me page in a real browser: its showcase reordered by dragging the cards of
# its stage, by mouse or by a held touch, and a card back equipped in its sheet
# kept in the band's preview once the page is restored from the cache.
class MePageTest < ApplicationSystemTestCase
  include CatalogSeeds
  include GameSets
  include SteamSignIn
  include Holdings
  include PlayerGameRows

  PHONE = [ 390, 844 ].freeze

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
  end

  def sign_in_to_me
    sign_in_browser
    visit me_path(locale: :en)
    assert_selector ".me[data-controller=me]"
  end

  def modal?(id) = evaluate_script("document.getElementById('#{id}').matches(':modal')")

  def assert_modal(id)
    assert_selector "dialog##{id}", visible: true
    eventually("##{id} should be a modal dialog") { modal?(id) }
    eventually("##{id} should be done rising") { evaluate_script("document.getElementById('#{id}').getAnimations({ subtree: true }).length === 0") }
  end

  def open_sheet(opener, id)
    find(opener).click
    assert_modal(id)
  end

  def choose_two_cards
    [ catalog_card_seasons(:common_card_one), catalog_card_seasons(:rare_card_one) ].each do |card|
      hold(@player, card.id)
      Game::AddToShowcase.new.call(player: @player, card_season_id: card.id).value!
    end
  end

  SLOT = ".profile-stage__slot[data-stage-order-target=slot]"

  def slot_titles = all(SLOT, visible: :all, minimum: 2).map { it[:"data-title"] }

  def assert_hand_dealt
    eventually("the stage's cards should be dealt") do
      evaluate_script("document.querySelector('.profile-stage__fan').getAnimations({ subtree: true }).every(it => it.animationName !== 'profile-stage-deal')")
    end
  end

  # A touch only lifts the card once held, so the moves wait past the hold.
  def carry_first_slot_onto_second(pointer_type: "mouse")
    execute_script(<<~JS)
      const slots = document.querySelectorAll(#{SLOT.to_json})
      const centre = (slot) => { const box = slot.getBoundingClientRect(); return [box.left + box.width / 2, box.top + box.height / 2] }
      const [fromX, fromY] = centre(slots[0])
      const [toX, toY] = centre(slots[1])
      const pointer = (type, x, y) => new PointerEvent(type, { bubbles: true, cancelable: true, pointerId: 1, pointerType: #{pointer_type.to_json}, isPrimary: true, button: 0, clientX: x, clientY: y })
      window.letGo = () => window.dispatchEvent(pointer("pointerup", toX, toY))
      const carry = () => {
        window.dispatchEvent(pointer("pointermove", (fromX + toX) / 2, (fromY + toY) / 2))
        window.dispatchEvent(pointer("pointermove", toX, toY))
      }
      slots[0].dispatchEvent(pointer("pointerdown", fromX, fromY))
      #{pointer_type == "touch" ? "setTimeout(carry, 600)" : "carry()"}
    JS
  end

  def let_go = execute_script("window.letGo()")

  def assert_carried(title, over:)
    assert_selector "#{SLOT}[data-dragging][data-title=\"#{title}\"]"
    assert_selector "#{SLOT}.profile-stage__slot--1[data-title=\"#{over}\"]"
    assert_selector ".profile-stage__placing", text: "PLACE 2 OF 2"
  end

  test "a card carried on Me makes the other slide into its place at once, then the new order is announced without a toast and kept after a reload; on a phone, a card held then carried does the same and takes its place once let go" do
    choose_two_cards
    sign_in_to_me
    first, second = slot_titles
    assert_hand_dealt

    carry_first_slot_onto_second
    assert_carried(first, over: second)
    assert_no_selector "#toasts .toast"
    let_go

    assert_selector "#profile-stage-status", text: "#{first} is now in place 2 of 2.", visible: :all
    assert_selector "#{SLOT}:first-child.profile-stage__slot--1[data-title=\"#{second}\"]"
    assert_no_selector "#toasts .toast"
    assert_no_selector ".profile-stage__placing", visible: true
    assert_selector ".profile-stage__name", text: /\A#{Regexp.escape(second)}\z/i
    visit me_path(locale: :en)
    assert_selector "#{SLOT}:first-child[data-title=\"#{second}\"]"

    resize_to(*PHONE)
    visit me_path(locale: :en)
    assert_selector ".me[data-controller=me]"
    first, second = slot_titles
    assert_hand_dealt

    carry_first_slot_onto_second(pointer_type: "touch")
    assert_carried(first, over: second)
    let_go

    assert_selector "#profile-stage-status", text: "#{first} is now in place 2 of 2.", visible: :all
    assert_selector "#{SLOT}:first-child[data-title=\"#{second}\"]"
  end

  test "a back equipped in its sheet shows in the band's preview at once, the page kept, and stays in the preview once the page is restored from the cache by Back, equipping going on from there" do
    unlock_card_back!(@player, "set-theme-rpg", Time.current)
    sign_in_to_me
    assert_selector ".me-back-opener [data-me-target=preview] .me-opener__value", text: "Standard"
    execute_script("window.stayedOnPage = true")

    open_sheet("a.me-back-opener", "me-back-sheet")
    find("[data-key='set-theme-rpg'] .back-picker__back").click

    assert_selector ".back-picker__tile--active[data-key='set-theme-rpg']"
    assert_selector "p[role=status]", text: "Card back equipped. RPG will show on your face-down cards.", visible: :all
    assert_selector ".me-back-opener [data-me-target=preview] .me-opener__value", text: "RPG", visible: :all
    assert_selector ".me[data-worn-back='set-theme-rpg']"
    assert evaluate_script("window.stayedOnPage")
    assert_equal "set-theme-rpg", active_card_back_of(@player)

    page.send_keys(:escape)
    assert_selector ".me-back-opener .me-opener__value", text: "RPG"
    visit me_path(locale: :en)
    assert_selector ".me-back-opener .me-opener__value", text: "RPG"

    Game::ChooseCardBack.new.call(player: @player, back: "standard").value!
    visit me_path(locale: :en)
    assert_selector ".me[data-controller=me]"
    open_sheet("a.me-back-opener", "me-back-sheet")
    find("[data-key='set-theme-rpg'] .back-picker__back").click
    assert_selector ".me-back-opener .me-opener__value", text: "RPG", visible: :all
    execute_script("document.querySelector('.me').dataset.restored = 'from-cache'")

    execute_script("Turbo.visit('#{home_path(locale: :en)}')")
    assert_no_selector ".me"
    go_back

    assert_selector ".me[data-restored=from-cache][data-worn-back='set-theme-rpg']"
    assert_selector ".me-back-opener .me-opener__value", text: "RPG"
    open_sheet("a.me-back-opener", "me-back-sheet")
    find("[data-key=standard] .back-picker__back").click
    assert_selector ".back-picker__tile--active[data-key=standard]"
    assert_selector ".me-back-opener .me-opener__value", text: "Standard", visible: :all
    find("[data-key='set-theme-rpg'] .back-picker__back").click
    assert_selector ".me-back-opener .me-opener__value", text: "RPG", visible: :all
    assert_equal "set-theme-rpg", active_card_back_of(@player)
  end
end
