require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"

# The settings screen and the one motion switch: "Animations réduites" is
# SYSTÈME / OUI / NON, kept on the player and mirrored in a cookie; the
# server renders OUI as `html[data-motion=reduced]` (and drops the
# view-transition meta) and NON as `html[data-motion=full]`, which overrides
# the system's preference. CSS and Stimulus both read that one
# attribute: nothing loops and nothing slides, signed in or out, and the
# switch is live.
class SettingsTest < ApplicationSystemTestCase
  include GamePacks
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
  end

  def sign_in(path = nil)
    sign_in_browser
    visit path if path
  end

  def forced? = page.evaluate_script("document.documentElement.dataset.motion") == "reduced"

  def view_transition_meta? = page.evaluate_script("document.querySelector('meta[name=view-transition]') !== null")

  # Infinite animations running on the page, by what animates.
  def loops
    page.evaluate_script(<<~JS)
      document.getAnimations()
        .filter((animation) => animation.playState === "running" && animation.effect.getComputedTiming().iterations === Infinity)
        .map((animation) => animation.animationName || animation.transitionProperty || "?")
    JS
  end

  test "with the setting on, nothing loops on the hub, the booster screen and the library, and the switch is live" do
    create_pack(@player)
    sign_in
    visit booster_path(locale: :en)
    assert_selector ".booster-canister"
    eventually("the booster screen loops with motion on: the check means something") { loops.any? }

    # Live: the attribute alone stops every loop.
    page.execute_script("document.documentElement.dataset.motion = 'reduced'")
    assert_empty loops, "no loop should run with data-motion=reduced"

    @player.update!(reduced_motion: true)
    [ home_path(locale: :en), booster_path(locale: :en), library_path(locale: :en) ].each do |path|
      visit path
      assert forced?, path
      assert_empty loops, path
    end
  end

  test "under the system's reduced motion nothing loops without the setting, and an explicit no brings the loops back" do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    visit card_path(locale: :en, slug: "portal")

    assert_not forced?
    assert_empty loops

    page.driver.browser.manage.add_cookie(name: "motion", value: "full", path: "/")
    visit card_path(locale: :en, slug: "portal")

    assert_selector "html[data-motion=full] .live-marker__dot", visible: :all
    assert_not_empty loops, "the LIVE marker blinks when the setting asks for full motion"
    assert view_transition_meta?
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "" } ])
  end
end
