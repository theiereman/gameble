require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"

# POST /:locale/trades/:token/messages/read: the thread posts it when it opens or a message arrives while it is visible.
class TradeMessageReadsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include Friendships
  include GameTrades

  def sign_in_origin = "/en"

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@lea, @hugo, status: "open", proposed_at: 1.hour.ago, expires_at: 6.days.from_now)
    @message = Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body: "Still free?").value!
  end

  def mark(token = @trade.token) = post(trade_message_reads_path(token:, locale: :en))

  test "the reader's pointer moves to the newest message: 204, no body, and the bell line goes" do
    sign_in @hugo
    assert_equal 1, Game::BellItems.call(@hugo).messages.size

    mark

    assert_response :no_content
    assert_empty response.body
    assert_empty Game::BellItems.call(@hugo).messages
  end

  test "opening the trade page by a GET leaves the message unread" do
    sign_in @hugo

    get trade_path(token: @trade.token, locale: :en)

    assert_equal 1, Game::BellItems.call(@hugo).messages.size
  end

  test "a stranger and an unknown token are 404 and write nothing" do
    sign_in @max

    mark
    assert_response :not_found
    mark("A" * 24)
    assert_response :not_found

    assert_equal 1, Game::BellItems.call(@hugo).messages.size
  end

  test "a visitor writes nothing" do
    mark

    assert_not response.successful?
    assert_equal 1, Game::BellItems.call(@hugo).messages.size
  end

  test "sixty reads a minute are answered; the sixty-first is throttled" do
    sign_in @hugo

    with_counting_rate_limit(TradeMessageReadsController) do
      60.times { mark and assert_response :no_content }
      mark

      assert_response :too_many_requests
    end
  end
end
