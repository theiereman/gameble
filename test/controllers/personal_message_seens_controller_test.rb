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

  def mark(mechanism: @mechanism, situation: "new_player", register: "direction", window: nil)
    post personal_message_seen_path(locale: :en, situation:, register:, mechanism:, window:), as: :json
  end

  def history = Game::PersonalMessageHistory.call(@hugo, from: Time.utc(2000), before: Time.utc(2100))

  def seen_mechanisms = history.keys.map { [ it.situation.to_s, it.register.to_s, it.mechanism ] }

  def seen_times = history.values

  test "the message is remembered for the player: 204, no body" do
    sign_in(@hugo)

    mark

    assert_response :no_content
    assert_empty response.body
    assert_equal [ [ "new_player", "direction", @mechanism ] ], seen_mechanisms
  end

  test "a late beacon is recorded inside the day it names" do
    sign_in(@hugo)
    shown = Time.utc(2026, 12, 16)

    travel_to(shown + 1.day + 1.minute) { mark(window: shown.to_i) }

    assert_response :no_content
    assert_equal [ shown + 1.day - 1.second ], seen_times
  end

  test "a window that is not a day start, or that lies in the future, is refused with nothing written" do
    sign_in(@hugo)

    assert_no_difference -> { history.size } do
      [ Time.current.beginning_of_day.utc.to_i + 3600, (Time.current.beginning_of_day.utc + 1.day).to_i, "abc" ].each do |window|
        mark(window:)
        assert_response :unprocessable_content
      end
    end
  end

  test "marking it twice in the same window leaves one row" do
    sign_in(@hugo)

    2.times { mark and assert_response :no_content }

    assert_equal [ [ "new_player", "direction", @mechanism ] ], seen_mechanisms
  end

  test "a message the library does not hold is refused and nothing is written" do
    sign_in(@hugo)

    assert_no_difference -> { history.size } do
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
    assert_no_difference -> { history.size } do
      post "/en/personal-message/new_player/direction/Bad-Name/seen", as: :json
    end
    assert_response :not_found
  end

  test "a visitor writes nothing" do
    assert_no_difference -> { history.size } do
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
