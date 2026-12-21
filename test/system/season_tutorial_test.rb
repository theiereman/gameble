require "application_system_test_case"
require_relative "../support/steam_sign_in"

# The season tutorial on a phone with its browser bars showing: only a browser measures that no step hides its caption.
class SeasonTutorialTest < ApplicationSystemTestCase
  include SteamSignIn

  STEPS = [ /Winning/i, /Playing a card/i, /Striking/i, /The slots/i, /Families/i, /Fatigue/i ].freeze

  test "a first visit opens the season tutorial, each step shows its caption above the buttons, and it is offered once" do
    sign_in_browser(accounts_players(:player).steam_id)
    execute_script("localStorage.removeItem(#{SEASON_TUTORIAL_SEEN.to_json})")
    resize_to(412, 915)
    visit duels_path(locale: :en)

    STEPS.each do |title|
      assert_selector "#season-tutorial[open] h3", text: title
      eventually("the caption of #{title.source} should be readable") { caption_bottom <= foot_top }
      click_button(title == STEPS.last ? "GOT IT" : "CONTINUE")
    end
    assert_no_selector "#season-tutorial[open]"

    visit duels_path(locale: :en)
    click_link "HOW TO PLAY"
    assert_selector "#season-tutorial[open] h3", text: STEPS.first
  end

  private
    def caption_bottom = edge(".duel-tutorial__step:not([hidden]) .duel-tutorial__caption", "bottom")

    def foot_top = edge(".duel-tutorial__foot", "top")

    def edge(selector, side)
      evaluate_script("document.querySelector(#{"#season-tutorial #{selector}".to_json}).getBoundingClientRect().#{side}")
    end
end
