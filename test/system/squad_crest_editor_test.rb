require "application_system_test_case"
require_relative "../support/exact_viewport"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"

class SquadCrestEditorTest < ApplicationSystemTestCase
  include ExactViewport
  include SquadFixtures
  include SteamSignIn

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    sign_in_browser(@world.public_members.first.steam_id)
  end

  test "the leader draws a crest, is asked before leaving it unsaved, saves it and reads it on the squad page head" do
    visit squad_settings_path(locale: :en, token: @squad.token)
    find("a.squad__crest-edit[aria-label='Edit the crest']").click
    assert_selector "svg[role=img][aria-label='Crest: shield, plain, deep blue and gold, star, white']"

    choose "Round", allow_label_click: true
    choose "Chevron", allow_label_click: true
    within(".crest-editor__colors", text: /Colour 1/i) { choose "Violet", allow_label_click: true }
    choose "Eagle", allow_label_click: true
    assert_selector "svg[role=img][aria-label='Crest: round, chevron, violet and gold, eagle, white']"
    assert_selector "#crest-editor-color-1", text: /Colour 1 · Violet/i
    assert_equal "shield", @squad.reload.crest_shape

    execute_script("Turbo.visit('#{squad_path(locale: :en, token: @squad.token)}')")
    within("#confirm-dialog", text: "Leave without saving the crest?") { click_on "Cancel" }
    assert_current_path squad_crest_path(locale: :en, token: @squad.token)
    assert_selector "svg[role=img][aria-label='Crest: round, chevron, violet and gold, eagle, white']"

    click_on "Save"
    assert_current_path squad_settings_path(locale: :en, token: @squad.token)
    assert_selector ".toast", text: "Crest saved."

    visit squad_path(locale: :en, token: @squad.token)
    assert_selector ".squad__head svg.crest--size-96 > g.crest-swatch--violet"
    assert_selector ".squad__head svg.crest--size-96 > g.crest-swatch--gold path"
  end

  test "on a phone the preview sits above the pickers, Save under the last one, and nothing scrolls sideways at 200 % text" do
    viewport(320, 700)
    visit squad_crest_path(locale: :en, token: @squad.token)

    assert_selector ".crest-editor__preview svg.crest"
    assert evaluate_script(<<~JS), "the preview should sit above the pickers and Save under the last one"
      (() => {
        const top = (selector) => document.querySelector(selector).getBoundingClientRect().top
        const pickers = [...document.querySelectorAll(".crest-editor__picker")]
        const last = pickers[pickers.length - 1].getBoundingClientRect().bottom
        return top(".crest-editor__preview") < top(".crest-editor__pickers") && top(".crest-editor__submit") >= last
      })()
    JS
    assert_equal 128, evaluate_script("document.querySelector('.crest-editor__preview svg.crest').getBoundingClientRect().width")
    assert_no_horizontal_scroll
    execute_script("document.documentElement.style.fontSize = '200%'")
    assert_no_horizontal_scroll
  ensure
    execute_script("document.documentElement.style.fontSize = ''")
    viewport(*SCREEN_SIZE)
  end

  private

  def assert_no_horizontal_scroll
    eventually("the page should not scroll sideways") { evaluate_script("document.documentElement.scrollWidth <= window.innerWidth") }
  end
end
