require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"

class Game::Conversations::MessageExportAndReleaseTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
    post(@hugo, "hello")
    post(@lea, "answer")
    post(@hugo, "again")
    Game::Conversations::MarkConversationRead.new.call(player: @lea, trade_token: @trade.token).value!
  end

  def post(player, body) = Game::Conversations::PostMessage.new.call(player:, trade_token: @trade.token, body:).value!

  test "an export lists the messages the player wrote, oldest first, and none by the other player" do
    rows = Game::ExportOf.call(@hugo).messages

    assert_equal %w[hello again], rows.map(&:body)
    assert_equal [ @trade.token ], rows.map(&:trade_token).uniq
    assert_equal [ "answer" ], Game::ExportOf.call(@lea).messages.map(&:body)
  end

  test "an export keeps a message a ban hid, since it is the player's own" do
    Game::Conversations::HideMessagesOfBannedPlayer.new.call(player: @hugo).value!

    assert_equal %w[hello again], Game::ExportOf.call(@hugo).messages.map(&:body)
  end

  test "a player with no thread exports no message" do
    assert_empty Game::ExportOf.call(accounts_players(:administrator)).messages
  end

  test "releasing a player deletes their messages and read pointers and leaves the other player's thread readable" do
    Game::ReleasePlayer.new.call(player: @lea).value!

    assert_equal 0, Game::Message.where(author_id: @lea.id).count
    assert_equal 0, Game::ConversationRead.where(player_id: @lea.id).count
    assert_equal %w[hello again], Game::Message.shown_to(@hugo).order(:id).pluck(:body)
  end
end
