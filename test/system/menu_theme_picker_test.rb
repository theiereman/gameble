require "application_system_test_case"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/game/test/support/set_tiers"

# The menu theme picker of the Me page: a theme picked in its sheet recolours
# the open screen at once and is still worn after a reload, and the default
# theme takes the colours off again.
class MenuThemePickerTest < ApplicationSystemTestCase
  include GameSets
  include SteamSignIn
  include SetTiers

  OPENER = "a.me-opener[href='#me-theme-sheet']"
  SHEET = "#me-theme-sheet"
  STYLESHEET = "app/frontend/styles/menu-themes.css"
  PRIMARY_BUTTON = "#confirm-dialog .button--primary"

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
  end

  def sign_in_to_me
    sign_in_browser
    visit_me
  end

  def visit_me
    visit me_path(locale: :en)
    assert_selector ".me[data-controller~=me]"
  end

  def open_sheet
    find(OPENER).click
    assert_selector "dialog#{SHEET}", visible: true
    eventually("the sheet should be a modal dialog") { evaluate_script("document.querySelector('#{SHEET}').matches(':modal')") }
    eventually("the sheet should be done rising") { evaluate_script("document.querySelector('#{SHEET}').getAnimations({ subtree: true }).length === 0") }
  end

  def radio(key) = "#{SHEET} [data-key=#{key}] [role=radio]"

  def complete(key)
    set_id = insert_set([], { complete: 5 }, key:)
    record_set_tier!(@player, set_id, "complete")
  end

  def stored_theme = @player.reload.menu_theme

  def colour_of(theme, token)
    rule = Rails.root.join(STYLESHEET).read[/^\[data-menu-theme="#{theme}"\] \{.*?^\}/m]
    hex = rule[/#{token}: #(\h{3,6});/, 1]
    hex = hex.chars.map { it * 2 }.join if hex.size == 3
    "rgb(#{hex.scan(/../).map(&:hex).join(", ")})"
  end

  def primary_of(theme) = colour_of(theme, "--color-primary")

  def assert_sample_of(theme)
    original_accent, button = colour_of("default", "--color-accent"), primary_of(theme)
    sample = "#{SHEET} [data-key=#{theme}] .menu-theme-picker__sample"
    eventually("the #{theme} tile's sample should show its own accent and its own button, #{button}") do
      accent = evaluate_script("getComputedStyle(document.querySelector('#{sample} .menu-theme-picker__accent')).backgroundColor")
      (accent == original_accent) == (theme == "default") &&
        evaluate_script("getComputedStyle(document.querySelector('#{sample} .menu-theme-picker__button')).backgroundColor") == button
    end
  end

  def assert_primary_button_of(theme)
    expected = primary_of(theme)
    eventually("a primary button should be drawn in #{expected}, the #{theme} theme's") do
      evaluate_script("getComputedStyle(document.querySelector(#{PRIMARY_BUTTON.to_json}), '::before').backgroundColor") == expected
    end
  end

  def assert_wearing(theme, name)
    assert_selector "html[data-menu-theme=#{theme}]"
    assert_primary_button_of theme
    assert_selector "#{OPENER} .me-opener__value", text: name, visible: :all
  end

  def assert_wearing_the_default_theme
    assert_no_selector "html[data-menu-theme]"
    assert_primary_button_of "default"
    assert_selector "#{OPENER} .me-opener__value", text: "Original blue", visible: :all
  end

  test "RPG picked in the sheet is active and recolours the open screen at once, and still after a reload; the default theme takes the colours off" do
    complete("rpg")
    sign_in_to_me
    assert_wearing_the_default_theme
    execute_script("window.stayedOnPage = true")

    open_sheet
    assert_selector "#{SHEET}[aria-labelledby='me-theme-sheet-title'] #me-theme-sheet-title", text: /\AMenu theme\z/i
    assert_selector "#{SHEET} [role=radiogroup][aria-labelledby='me-theme-sheet-title'] [role=radio]", count: 44
    assert_selector "#{radio("default")}[aria-checked=true]", text: /active/i
    assert_selector "#{radio("rpg")}[aria-checked=false]", text: /choose/i
    find(radio("rpg")).click

    assert_selector "#{radio("rpg")}[aria-checked=true]", text: /active/i
    assert_selector "#{radio("default")}[aria-checked=false]", text: /choose/i
    assert_selector "#{SHEET} p[role=status]", text: "Menu theme applied. Your menus now wear the colours of RPG.", visible: :all
    assert_wearing "rpg", "RPG"
    assert_sample_of "default"
    assert_sample_of "horror"
    assert evaluate_script("window.stayedOnPage")
    assert_no_selector "#toasts .toast"
    assert_equal "rpg", stored_theme

    visit_me
    assert_wearing "rpg", "RPG"
    open_sheet
    assert_selector "#{radio("rpg")}[aria-checked=true]", text: /active/i
    find(radio("default")).click

    assert_selector "#{radio("default")}[aria-checked=true]", text: /active/i
    assert_selector "#{radio("rpg")}[aria-checked=false]", text: /choose/i
    assert_selector "#{SHEET} p[role=status]", text: "Menu theme removed. Your menus are back to their original colours.", visible: :all
    assert_wearing_the_default_theme
    assert_nil stored_theme

    visit_me
    assert_wearing_the_default_theme
  end
end
