require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"

# POST /:locale/personal-message/:situation/:register/:mechanism/seen: the hub says a personal message is on screen;
# 204 and no body, 422 for a message the library does not hold.
class PersonalMessageSeensControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn

  setup do
    @hugo = accounts_players(:player)
    @mechanism = Game::PersonalTemplates.library(:new_player, :direction, locale: :fr).keys.first
  end

  def mark(mechanism: @mechanism, situation: "new_player", register: "direction")
    post personal_message_seen_path(locale: :en, situation:, register:, mechanism:), as: :json
  end

  def views = Game::PersonalMessageView.where(player_id: @hugo.id).pluck(:situation, :register, :mechanism)

  test "the message is remembered for the player: 204, no body" do
    sign_in(@hugo)

    mark

    assert_response :no_content
    assert_empty response.body
    assert_equal [ [ "new_player", "direction", @mechanism ] ], views
  end

  test "marking it twice in the same window leaves one row" do
    sign_in(@hugo)

    2.times { mark and assert_response :no_content }

    assert_equal 1, views.size
  end

  test "a message the library does not hold is refused and nothing is written" do
    sign_in(@hugo)

    assert_no_difference -> { Game::PersonalMessageView.count } do
      mark(mechanism: "invented")
      assert_response :unprocessable_content
      mark(situation: "nobody")
      assert_response :unprocessable_content
      mark(register: "cousin")
      assert_response :unprocessable_content
    end
  end

  test "every message of the library has a route" do
    Game::PlayerSituation::PRECEDENCE.product(Game::PersonalTemplates::REGISTERS).each do |situation, register|
      Game::PersonalTemplates.library(situation, register, locale: :fr).each_key do |mechanism|
        assert_nothing_raised { personal_message_seen_path(locale: :en, situation:, register:, mechanism:) }
      end
    end
  end

  test "a path that is not a message name has no route" do
    sign_in(@hugo)

    assert_raises(ActionController::UrlGenerationError) { mark(mechanism: "../x") }
    assert_no_difference -> { Game::PersonalMessageView.count } do
      post "/en/personal-message/new_player/direction/Bad-Name/seen", as: :json
    end
    assert_response :not_found
  end

  test "a visitor writes nothing" do
    assert_no_difference -> { Game::PersonalMessageView.count } do
      mark
    end

    assert_not response.successful?
  end

  test "sixty marks a minute are answered; the sixty-first is throttled" do
    sign_in(@hugo)

    with_counting_rate_limit(PersonalMessageSeensController) do
      60.times { mark and assert_response :no_content }
      mark

      assert_response :too_many_requests
      assert_equal "60", response.headers["Retry-After"]
    end
  end
end
