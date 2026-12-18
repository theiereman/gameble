require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"

class Game::Conversations::MarkConversationReadTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @eve = accounts_players(:administrator)
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
  end

  def post(player, body = "hello") = Game::Conversations::PostMessage.new.call(player:, trade_token: @trade.token, body:).value!
  def mark(player = @hugo, token = @trade.token) = Game::Conversations::MarkConversationRead.new.call(player:, trade_token: token)
  def unread(player = @hugo) = Game::BellItems.call(player).messages
  def pointer(player = @hugo) = Game::ConversationRead.find_by(player_id: player.id)&.last_read_message_id

  test "the other player's messages are one bell line with their count, and reading the thread clears it" do
    post(@lea)
    newest = post(@lea, "second")

    line = unread.sole
    assert_equal [ @trade.token, @lea, newest.token, 2 ], [ line.trade_token, line.player, line.newest_token, line.count ]

    assert mark.success?

    assert_equal newest.id, pointer
    assert_empty unread
  end

  test "a message after the pointer lights the bell again with a new line key" do
    post(@lea)
    before = unread.sole.newest_token
    mark
    post(@lea, "again")

    line = unread.sole
    assert_equal 1, line.count
    assert_not_equal before, line.newest_token
  end

  test "the author's own messages never count for the author, only for the other player" do
    post(@hugo)

    assert_empty unread
    assert_equal 1, unread(@lea).sole.count
  end

  test "a hidden message does not count" do
    message = post(@lea)
    message.update!(hidden_at: Time.current, hidden_by: "ban")

    assert_empty unread
  end

  test "the pointer never moves back" do
    first = post(@lea)
    mark
    Game::ConversationRead.update_all(last_read_message_id: first.id + 100)
    mark

    assert_equal first.id + 100, pointer
  end

  test "an event is published only when the pointer advances" do
    post(@lea)
    reads = -> { Rails.configuration.event_store.read.of_type(Game::ThreadRead).count }

    mark
    assert_equal 1, reads.call

    assert mark.success?
    assert_equal 1, reads.call

    post(@lea, "again")
    mark
    assert_equal 2, reads.call
  end

  test "a trade without a thread is read without a write, a stranger is refused" do
    other = create_trade_row!(@hugo, @eve, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)

    assert mark(@hugo, other.token).success?
    assert_empty Game::ConversationRead.all
    assert_equal Dry::Monads::Failure(:trade_not_found), mark(@eve, @trade.token)
    assert_equal Dry::Monads::Failure(:trade_not_found), mark(@hugo, nil)
    assert_equal Dry::Monads::Failure(:player_required), mark(nil)
  end

  test "marking the line's key read through the bell hides it" do
    post(@lea)
    key = "message:#{@trade.token}:#{unread.sole.newest_token}"

    assert Game::MarkBellRead.new.call(player: @hugo, keys: [ key ]).success?
    assert_includes Game::BellReadKeys.call(@hugo).to_a, key
  end

  test "the thread tells its reader how many of the other player's messages are past the pointer" do
    post(@lea)
    post(@hugo, "mine")
    post(@lea, "second")
    thread = -> { Game::Conversations::TradeThread.for(@hugo, Game::TradesOf.find(@hugo, @trade.token)) }

    assert_equal 2, thread.call.unread

    mark
    assert_equal 0, thread.call.unread

    post(@lea, "third")
    assert_equal 1, thread.call.unread
  end
end
