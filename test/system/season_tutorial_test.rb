require "application_system_test_case"
require_relative "../support/steam_sign_in"

# Learning the season duel: the guided duel a first visit offers, its bubbles beside what they are about on a wide,
# low screen, and the rules a button opens. Only a browser measures where a bubble or a caption lands.
class SeasonTutorialTest < ApplicationSystemTestCase
  include SteamSignIn

  STEPS = [ /Winning/i, /Playing a card/i, /Striking/i, /The slots/i, /Families/i, /The bar shrinks/i ].freeze

  setup { sign_in_browser(accounts_players(:player).steam_id) }

  test "a first visit offers the guided duel, whose bubbles leave in sight what they ask for" do
    execute_script("localStorage.removeItem(#{GUIDED_DUEL_OFFERED.to_json})")
    resize_to(914, 560)
    visit duels_path(locale: :en)
    within("#guided-duel-offer[open]") { click_button "Play the guided duel" }

    within(".arena-guide") do
      assert_text "a lead of 100 points wins"
      click_button "Continue"
      assert_text "Play Squad on the open slot"
    end
    eventually("the bubble should leave the card and the slot in sight") { evaluate_script(<<~JS) }
      (() => {
        const box = (at) => at.getBoundingClientRect()
        const bubble = box(document.querySelector(".arena-guide"))
        const lit = [...document.querySelectorAll("[data-guide-lit]")].map(box)
        return lit.length === 2 && lit.every((one) =>
          one.right <= bubble.left || one.left >= bubble.right || one.bottom <= bubble.top || one.top >= bubble.bottom)
      })()
    JS
  end

  test "the rules open from their button only, each step showing its caption above the buttons" do
    resize_to(412, 915)
    visit duels_path(locale: :en)
    assert_no_selector "dialog[open]"
    click_link "HOW TO PLAY"

    STEPS.each do |title|
      assert_selector "#season-tutorial[open] h3", text: title
      eventually("the caption of #{title.source} should be readable") { caption_bottom <= foot_top }
      find(".duel-tutorial__next", text: title == STEPS.last ? "GOT IT" : "CONTINUE").click
    end
    assert_no_selector "#season-tutorial[open]"
  end

  private
    def caption_bottom = edge(".duel-tutorial__step:not([hidden]) .duel-tutorial__caption", "bottom")

    def foot_top = edge(".duel-tutorial__foot", "top")

    def edge(selector, side)
      evaluate_script("document.querySelector(#{"#season-tutorial #{selector}".to_json}).getBoundingClientRect().#{side}")
    end
end
