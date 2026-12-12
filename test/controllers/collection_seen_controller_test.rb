require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/library_requests"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/player_states"

# POST /:locale/library/seen: the collection page posts
# the latest gain it showed as new; the watermark keeps the greater value,
# never past now. JSON in, 204 or a JSON refusal out.
class CollectionSeenControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include LibraryRequests
  include SteamSignIn
  include PlayerStates

  setup do
    @player = accounts_players(:player)
  end

  def mark(up_to, locale: :en)
    post library_seen_path(locale:), params: { up_to: }.compact, as: :json
  end

  def watermark = player_state_values(@player, :collection_seen_up_to)

  def assert_json_error(status, code, message)
    assert_response status
    assert_equal({ "error" => { "code" => code, "message" => message } }, response.parsed_body)
  end

  test "a player's time becomes their watermark, to the microsecond: 204, no body" do
    sign_in(@player)
    up_to = 1.hour.ago.change(usec: 123_456)

    mark(up_to.utc.iso8601(6))

    assert_response :no_content
    assert_empty response.body
    assert_equal up_to, watermark
  end

  [ nil, "", "yesterday", "2026-13-45T99:00:00Z", 1_700_000_000 ].each do |up_to|
    test "an up_to of #{up_to.inspect} writes nothing: 422 invalid_time" do
      sign_in(@player)

      assert_no_changes -> { player_state_snapshot(@player) } do
        mark(up_to, locale: :fr)
      end
      assert_json_error :unprocessable_content, "invalid_time", I18n.t("errors.game.invalid_time", locale: :fr)
    end
  end

  test "a visitor writes nothing: 401 sign_in_required" do
    assert_no_changes -> { collection_watermarks } do
      mark(1.minute.ago.iso8601(6))
    end

    assert_json_error :unauthorized, "sign_in_required", I18n.t("authorization.sign_in_required", locale: :en)
  end

  test "a player banned since signing in is a visitor: 401" do
    sign_in(@player)
    @player.update_columns(banned_at: Time.current)

    mark(1.minute.ago.iso8601(6))

    assert_json_error :unauthorized, "sign_in_required", I18n.t("authorization.sign_in_required", locale: :en)
    assert_nil watermark
  end

  test "thirty marks a minute are answered; the thirty-first is throttled with Retry-After" do
    sign_in(@player)

    with_counting_rate_limit(CollectionSeenController) do
      30.times do
        mark(1.minute.ago.iso8601(6))
        assert_response :no_content
      end

      mark(1.minute.ago.iso8601(6))
      assert_json_error :too_many_requests, "throttled", I18n.t("library.seen.throttled", locale: :en)
      assert_equal "60", response.headers["Retry-After"]
    end
  end
end
