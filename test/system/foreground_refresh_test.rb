require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"

class ForegroundRefreshTest < ApplicationSystemTestCase
  include SteamSignIn
  include Friendships

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
  end

  def not_reloaded? = page.evaluate_script("window.liveMark === true")

  def a_minute_later = page.execute_script("const real = Date.now; Date.now = () => real.call(Date) + 60000")

  test "a screen that missed its broadcast catches up when it comes back to the foreground, without a reload" do
    sign_in_browser(@hugo.steam_id)
    visit friends_path(locale: :en)
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    page.execute_script("window.liveMark = true")
    assert_no_text "Lea"

    make_friends(@hugo, @lea)
    a_minute_later
    page.execute_script("window.dispatchEvent(new CustomEvent('gameble:screen-shown'))")

    assert_text "Lea"
    assert not_reloaded?
  end
end
