require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"

# POST /:locale/trades/:token/messages and the thread under a trade's board.
class TradeMessagesControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include Friendships
  include GameTrades

  def sign_in_origin = "/en"

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@lea, @hugo, status: "open", proposed_at: 1.hour.ago, expires_at: 6.days.from_now)
  end

  def send_message(body = "Is it still free?", token: @trade.token, **options)
    post trade_messages_path(token:, locale: :en), params: { body: }, **options
  end

  test "a participant's message answers as a turbo stream that appends the row, clears the field and confirms once" do
    sign_in @hugo

    send_message "Is it still free?", as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=append][target='thread-messages-#{@trade.token}'] li.trade-thread__message .trade-thread__body", text: "Is it still free?"
    assert_select "turbo-stream[action=update][target='thread-count-#{@trade.token}']", text: /1/
    assert_select "turbo-stream[action=replace][target='thread-form-#{@trade.token}'] textarea", text: ""
    assert_select "turbo-stream[action=append][target='thread-announcements-#{@trade.token}']", text: /Message sent\./
    assert_equal [ "Is it still free?" ], message_bodies
  end

  test "a message deleted before it is drawn answers nothing instead of failing" do
    sign_in @hugo

    thread = Game::Conversations::TradeThread
    original = thread.method(:message)
    thread.define_singleton_method(:message) { |*| nil }
    begin
      send_message "Gone", as: :turbo_stream
    ensure
      thread.define_singleton_method(:message, original)
    end

    assert_response :no_content
  end

  test "without turbo the message redirects to the trade" do
    sign_in @hugo

    send_message

    assert_redirected_to trade_path(token: @trade.token, locale: :en)
  end

  test "a refusal keeps the text in the field with its reason tied to it" do
    @trade.update!(status: "cancelled", closed_at: Time.current)
    sign_in @hugo

    send_message "Still there?", as: :turbo_stream

    assert_response :unprocessable_content
    assert_select "turbo-stream[action=replace][target='thread-form-#{@trade.token}'] textarea[aria-invalid=true][aria-describedby='thread-error-#{@trade.token}']", text: "Still there?"
    assert_select "#thread-error-#{@trade.token}", text: "That trade is already closed."
    assert_equal 0, message_count
  end

  test "a third player and an unknown trade find nothing and write nothing" do
    sign_in @max
    send_message
    assert_response :not_found
    send_message token: "A" * 24
    assert_response :not_found
    assert_equal 0, message_count
  end

  test "a visitor is sent away and writes nothing" do
    send_message

    assert_not response.successful?
    assert_equal 0, message_count
  end

  test "ten messages in thirty seconds are answered and the eleventh is refused with the wait" do
    sign_in @hugo

    with_counting_rate_limit(TradeMessagesController) do
      10.times { send_message "ok", as: :turbo_stream and assert_response :success }
      send_message "too many", as: :turbo_stream

      assert_response :too_many_requests
      assert_select "#thread-error-#{@trade.token}", text: "You are writing too fast. Try again in 30 seconds."
      assert_select "textarea", text: "too many"
    end
  end

  test "the board of an open trade shows its thread with the field and the board of a closed one the closed line" do
    travel_to Time.utc(2026, 6, 1, 12)
    @trade.update!(proposed_at: 1.hour.ago, expires_at: 6.days.from_now)
    sign_in @hugo
    Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body: "Hello Hugo").value!

    get trade_path(token: @trade.token, locale: :en)

    assert_select "#trade-thread-heading", text: "Messages"
    assert_select "#thread-count-#{@trade.token}", text: "1"
    assert_select "#thread-messages-#{@trade.token}[tabindex='0'] li .trade-thread__author", text: "Lea"
    assert_select "#thread-announcements-#{@trade.token}[role=status][aria-live=polite]:empty"
    assert_select "label[for='thread-field-#{@trade.token}']", text: "Your message"
    assert_select "form.trade-thread__form button[type=submit]", text: "Send"
    assert_html_fixture "trade_thread", "section.trade-thread"

    @trade.update!(status: "accepted", closed_at: Time.current)
    get trade_path(token: @trade.token, locale: :en)

    assert_select "form.trade-thread__form", count: 0
    assert_select "#trade-thread", text: /Trade over: messages read-only/
    assert_select "#thread-messages-#{@trade.token} li", count: 1
  end

  test "the thread of an empty trade says so, and no id of the database reaches the markup" do
    sign_in @hugo

    get trade_path(token: @trade.token, locale: :en)

    assert_select "#thread-empty-#{@trade.token}", text: /No message yet\./
    assert_no_match(/#{Regexp.escape("thread-")}\d+\b/, response.body)
  end
end
