require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"
require_relative "../../app/domains/accounts/test/support/moderation_records"

# POST /:locale/messages/:token/report and the menu on the other player's rows.
class TradeMessageReportsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Friendships
  include GameTrades
  include ModerationRecords

  def sign_in_origin = "/en"

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@lea, @hugo, status: "open", proposed_at: 1.hour.ago, expires_at: 6.days.from_now)
    @message = Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body: "Send me your cards").value!
    @own = Game::Conversations::PostMessage.new.call(player: @hugo, trade_token: @trade.token, body: "No").value!
  end

  def report_message(token = @message.token, reason: "harassment", locale: :en)
    post message_report_path(locale:, token:), params: { reason: }
  end

  test "the other player's rows carry the menu with SIGNALER and a dialog, the player's own rows do not" do
    sign_in @hugo

    get trade_path(token: @trade.token, locale: :fr)

    assert_select "#message-#{@message.token} button[popovertarget='message-actions-#{@message.token}'][aria-label^='Plus d\\'actions sur le message de Lea de ']"
    assert_select "#message-actions-#{@message.token} button[aria-haspopup=dialog]", text: "Signaler"
    assert_select "dialog#message-report-#{@message.token} form[action=?]", message_report_path(locale: :fr, token: @message.token)
    assert_select "dialog#message-report-#{@message.token} input[type=radio][name=reason]", 3
    assert_select "#message-#{@own.token} button", false
    assert_select "#message-report-#{@own.token}", false
  end

  test "a report keeps the text as the reporter saw it, names the author, and thanks the reporter" do
    sign_in @hugo

    assert_difference -> { report_count }, 1 do
      report_message
    end

    assert_redirected_to trade_path(locale: :en, token: @trade.token)
    report = sole_report
    assert_equal [ @hugo, @lea, "trade_message", @message.token, "Send me your cards", "harassment" ],
      [ report.reporter, report.reported, report.subject_kind, report.subject_token, report.subject_text, report.reason ]
    @message.update_columns(body: "Edited afterwards")
    assert_equal "Send me your cards", report.reload.subject_text
    follow_redirect!
    assert_select ".toast", text: /The moderation team will review this message\. Lea will not see who reported it\./
  end

  test "reporting the same message twice keeps one report" do
    sign_in @hugo

    2.times { report_message }

    assert_equal 1, report_count
  end

  test "params never name a player or a text" do
    sign_in @hugo

    post message_report_path(locale: :en, token: @message.token), params: { reason: "other", subject_text: "forged", player: @hugo.token }

    assert_equal [ @lea, "Send me your cards" ], [ sole_report.reported, sole_report.subject_text ]
  end

  test "a player outside the thread, the author and an unknown token find nothing and write nothing" do
    sign_in @max
    report_message
    assert_response :not_found

    sign_in @lea
    report_message
    assert_response :not_found

    sign_in @hugo
    report_message("A" * 24)
    assert_response :not_found
    assert_equal 0, report_count
  end

  test "an invalid reason is refused with the reason's alert" do
    sign_in @hugo

    report_message(reason: "nonsense")

    assert_redirected_to trade_path(locale: :en, token: @trade.token)
    assert_equal 0, report_count
  end

  test "a visitor is sent away and writes nothing" do
    report_message

    assert_not response.successful?
    assert_equal 0, report_count
  end

  test "banning the author handles the report of the message" do
    sign_in @hugo
    report_message
    Accounts::BanPlayer.new.call(staff: @max, player: @lea, reason: "abuse").value!

    assert_not_nil sole_report.handled_at
  end
end
