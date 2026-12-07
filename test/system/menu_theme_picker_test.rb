require "application_system_test_case"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"

# The menu theme picker of the Me page: a theme picked in its sheet recolours
# the open screen at once and is still worn after a reload, a locked theme
# states its set's progress and sends nothing, and the default theme takes
# the colours off again.
class MenuThemePickerTest < ApplicationSystemTestCase
  include GameSets
  include SteamSignIn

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
    assert_selector ".me[data-controller=me]"
  end

  def open_sheet
    find(OPENER).click
    assert_selector "dialog#{SHEET}", visible: true
    eventually("the sheet should be a modal dialog") { evaluate_script("document.querySelector('#{SHEET}').matches(':modal')") }
    eventually("the sheet should be done rising") { evaluate_script("document.querySelector('#{SHEET}').getAnimations({ subtree: true }).length === 0") }
  end

  def radio(key) = "#{SHEET} [data-key=#{key}] [role=radio]"

  def assert_focused(selector)
    eventually("the focus should be on #{selector}") { evaluate_script("document.activeElement?.matches(#{selector.to_json})") }
  end

  def complete(key)
    set_id = insert_set([], { complete: 5 }, key:)
    Game::SetTier.create!(player_id: @player.id, set_id:, tier: "complete", reached_by: "trade", reached_at: Time.current)
  end

  def hold_one_card_of_four(key)
    members = [ catalog_card_seasons(:common_card_one).id, catalog_card_seasons(:rare_card_one).id, *unheld_cards(2) ]
    insert_set(members, { bronze: 1, complete: 4 }, key:)
    Game::Holding.create!(player_id: @player.id, card_season_id: members.first, quantity: 1)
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
      evaluate_script("getComputedStyle(document.querySelector(#{PRIMARY_BUTTON.to_json})).backgroundColor") == expected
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

  test "a locked theme shows its set's progress and, once chosen, its condition, and sends nothing; arrow keys move between themes without choosing and Enter chooses" do
    complete("rpg")
    hold_one_card_of_four("horror")
    Game::ChooseMenuTheme.new.call(player: @player, theme: "rpg").value!
    sign_in_to_me
    open_sheet
    condition = "Complete the Horror set at 100% to unlock this theme."

    assert_selector "#{radio("horror")}[aria-disabled=true][aria-checked=false] .menu-theme-picker__progress", text: "Horror set · 1/4 cards"
    assert_selector "#{radio("horror")} .visually-hidden", text: "Locked. Horror set, 1 of 4 cards.", visible: :all
    assert_no_selector "#{radio("horror")} [data-menu-theme-picker-target=note]", visible: true
    find(radio("horror")).click

    assert_selector "#{radio("horror")} [data-menu-theme-picker-target=note]", text: condition
    assert_selector "#{SHEET} p[role=status]", text: condition, visible: :all
    assert_focused radio("horror")
    assert_selector "#{radio("horror")}[aria-checked=false]"
    assert_selector "#{radio("rpg")}[aria-checked=true]"
    assert_wearing "rpg", "RPG"
    assert_equal "rpg", stored_theme

    page.send_keys(:right)
    assert_focused radio("zombies")
    page.send_keys(:home)
    assert_focused radio("default")
    assert_selector "#{radio("rpg")}[aria-checked=true]"
    assert_equal "rpg", stored_theme

    page.send_keys(:enter)

    assert_selector "#{radio("default")}[aria-checked=true]"
    assert_no_selector "#{radio("horror")} [data-menu-theme-picker-target=note]", visible: true
    assert_wearing_the_default_theme
    assert_nil stored_theme
  end

  test "Space chooses the focused theme, and a choice the network loses says so in its tile, the active theme kept" do
    complete("rpg")
    sign_in_to_me
    open_sheet
    failure = "The menu theme could not be applied. Try again."

    find(radio("rpg")).send_keys(:space)

    assert_selector "#{radio("rpg")}[aria-checked=true]"
    assert_wearing "rpg", "RPG"

    execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")
    find(radio("default")).click

    assert_selector "#{radio("default")} .menu-theme-picker__note--refusal", text: failure
    assert_selector "#{SHEET} p[role=status]", text: failure, visible: :all
    assert_selector "#{radio("rpg")}[aria-checked=true]"
    assert_selector "#{radio("default")}[aria-checked=false]"
    assert_wearing "rpg", "RPG"
    assert_equal "rpg", stored_theme
  end

  test "a theme lost since the sheet was drawn is refused in the server's words, in its tile: the active theme stays and nothing is recoloured" do
    complete("rpg")
    sign_in_to_me
    open_sheet
    Game::SetTier.where(player_id: @player.id).delete_all

    find(radio("rpg")).click

    assert_selector "#{radio("rpg")} .menu-theme-picker__note--refusal", text: "This menu theme is still locked."
    assert_selector "#{SHEET} p[role=status]", text: "This menu theme is still locked.", visible: :all
    assert_selector "#{radio("default")}[aria-checked=true]"
    assert_selector "#{radio("rpg")}[aria-checked=false]"
    assert_wearing_the_default_theme
    assert_no_selector "#toasts .toast"
    assert_nil stored_theme
  end
end
