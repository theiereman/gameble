require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"

class Game::Conversations::MessageForReportTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
    @message = Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body: "Send me your cards").value!
  end

  def subject_for(reporter, token = @message.token) = Game::Conversations::MessageForReport.call(reporter, token)

  test "the other player's message comes back with its author, token, text and trade" do
    subject = subject_for(@hugo).value!

    assert_equal [ @lea, @message.token, "Send me your cards", @trade.token ], [ subject.player, subject.token, subject.text, subject.trade_token ]
  end

  test "the text is the message as it was written, not a later reading of anything" do
    @message.update_columns(body: "Edited")

    assert_equal "Edited", subject_for(@hugo).value!.text
  end

  test "a message of a closed trade can still be reported" do
    @trade.update!(status: "accepted", closed_at: Time.current)

    assert subject_for(@hugo).success?
  end

  test "a player outside the thread, an author reporting themselves and an unknown token find nothing" do
    assert_equal :message_not_found, subject_for(@max).failure
    assert_equal :message_not_found, subject_for(@lea).failure
    assert_equal :message_not_found, subject_for(@hugo, "A" * 24).failure
    assert_equal :message_not_found, subject_for(@hugo, nil).failure
    assert_equal :message_not_found, subject_for(nil).failure
  end

  test "a message hidden from the reader cannot be reported" do
    @message.update!(hidden_at: Time.current, hidden_by: "ban")

    assert_equal :message_not_found, subject_for(@hugo).failure
  end
end
