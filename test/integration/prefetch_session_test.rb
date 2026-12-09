require "test_helper"
require_relative "../support/steam_sign_in"

class PrefetchSessionTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  PREFETCH = { "X-Sec-Purpose" => "prefetch" }.freeze

  test "a prefetched page never rewrites the session, so the flash of the request in flight reaches the page it redirects to" do
    sign_in(accounts_players(:player))
    post feedback_path(locale: :en), params: { feature: "duels", message: "The clock is too short." }
    assert_response :see_other

    get how_it_works_path(locale: :en), headers: PREFETCH
    assert_response :success
    assert_nil response.headers["Set-Cookie"]

    get duels_path(locale: :en)
    assert_select ".toast", text: /Thank you, your feedback is sent\./
  end

  test "a page the player opens still renews the session" do
    sign_in(accounts_players(:player))

    get how_it_works_path(locale: :en)

    assert_response :success
    assert_match(/_gameble_session=/, Array(response.headers["Set-Cookie"]).join("\n"))
  end
end
