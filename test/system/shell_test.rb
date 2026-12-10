require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_packs"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"

# The shell's toasts in a real browser, kept in order through a morph refresh.
class ShellTest < ApplicationSystemTestCase
  include CatalogSeeds
  include GamePacks
  include Holdings
  include SteamSignIn

  def sign_in(player, locale: :en)
    mock_steam_sign_in(player.steam_id)
    sign_in_browser(locale:)
    visit home_path(locale:)
  end

  # Runs Turbo's refresh of the page shown (as the hub's countdown does) and
  # waits for it to finish.
  def refresh_with_turbo
    page.execute_script(<<~JS)
      delete document.documentElement.dataset.testLoaded
      document.addEventListener("turbo:load", () => { document.documentElement.dataset.testLoaded = "" }, { once: true })
      Turbo.visit(location.href, { action: "replace" })
    JS
    assert_selector "html[data-test-loaded]", visible: :all
  end

  test "several toasts stay through a morph refresh of the hub, in their order" do
    sign_in(accounts_players(:player))
    page.execute_script(<<~JS)
      for (const message of ["First toast, kept through the refresh of the page for a while.", "Second toast, kept through the refresh of the page as well."]) {
        window.dispatchEvent(new CustomEvent("gameble:toast", { detail: { message } }))
      }
    JS
    assert_selector ".toasts .toast", text: "Second toast"

    refresh_with_turbo
    assert_selector ".toasts .toast", text: "First toast"
    assert_selector ".toasts .toast", text: "Second toast"
    messages = all(".toasts .toast__message", text: /kept through/).map(&:text)
    assert_match(/\AFirst toast/i, messages.first)
    assert_match(/\ASecond toast/i, messages.last)
  end
end
