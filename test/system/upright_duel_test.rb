require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"
require_relative "../support/exact_viewport"

# A season duel on a phone held upright, whose screen may be locked that way: the board is drawn on its side and a
# card still follows the finger to its slot.
class UprightDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include Decks
  include ExactViewport

  setup do
    @lea = accounts_players(:player)
    arena_deck_of(@lea)
    @duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    draw_cheapest_first(@duel)
    sign_in_browser(@lea.steam_id)
  end

  test "the board lies on its side over the whole screen and a card is dragged to its slot" do
    viewport(390, 750)
    visit duel_path(token: @duel.token, locale: :en)

    assert_selector ".arena-hand__card--playable"
    assert_equal({ "left" => 0, "top" => 0, "width" => 390, "height" => 750 }, box_of("#duel-board"))
    assert_operator box_of(".arena-row--mine")["left"], :<, box_of(".arena-row--theirs")["left"]
    assert_operator box_of(".arena-console__menu")["left"], :<, box_of(".arena-console__end")["left"]

    wait_for_the_deal
    find(".arena-hand__card--playable", match: :first).drag_to(find(".arena-row--mine .arena-slot[data-open=true]"))
    assert_selector ".arena-row--mine .arena-slot--planned .arena-hand__card"

    find(".arena-console__menu").click
    wait_for_dialog_to_finish_opening("#arena-menu")
    menu = box_of("#arena-menu")
    assert_operator menu["height"], :>, menu["width"]
    within("#arena-menu") { find(".modal__close").click }
    assert_no_selector "#arena-menu[open]"
  end

  private
    def wait_for_the_deal
      eventually("the hand should be dealt") do
        evaluate_script("[...document.querySelectorAll('.arena-hand__card')].every((card) => card.getAnimations().length === 0)")
      end
    end

    def box_of(selector)
      evaluate_script(<<~JS)
        (({ left, top, width, height }) => ({ left: Math.round(left), top: Math.round(top), width: Math.round(width), height: Math.round(height) }))(
          document.querySelector(#{selector.to_json}).getBoundingClientRect())
      JS
    end
end
