require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"
require_relative "../support/squad_fixtures"

class Game::Conversations::PostMessageTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades
  include SquadFixtures

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    make_friends(@hugo, @lea)
    @trade = open_trade(@hugo, @lea)
  end

  def open_trade(proposer, recipient) = create_trade_row!(proposer, recipient, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)

  def post(player, body = "hello", trade: @trade, **options)
    Game::Conversations::PostMessage.new.call(player:, trade_token: trade.token, body:, **options)
  end

  test "a participant posts on an open trade, the first message creates the thread and the event names both players" do
    result = post(@hugo, "  Is the second card still free?  ")

    message = result.value!
    assert_equal "Is the second card still free?", message.body
    assert_equal @hugo.id, message.author_id
    assert_equal @trade.id, Game::Conversation.sole.trade_id
    event = Rails.configuration.event_store.read.of_type(Game::MessagePosted).last
    assert_equal [ @hugo.id, @lea.id ].sort, event.data[:player_ids].sort
    assert_equal message.token, event.data[:message_token]
  end

  test "the second message joins the same conversation" do
    post(@hugo)
    post(@lea, "yes")

    assert_equal 1, Game::Conversation.count
    assert_equal %w[hello yes], Game::Message.order(:id).pluck(:body)
  end

  test "a trade that is no longer open refuses and writes nothing" do
    %w[accepted declined cancelled].each do |status|
      @trade.update!(status:, closed_at: Time.current)

      assert_equal :trade_not_open, post(@hugo, trade: @trade).failure, status
    end
    assert_equal 0, Game::Message.count
  end

  test "an expired trade is read-only too" do
    @trade.update!(expires_at: 1.minute.ago)

    assert_equal :trade_not_open, post(@lea).failure
  end

  test "an empty, blank or too long body is refused" do
    assert_equal :message_empty, post(@hugo, "   ").failure
    assert_equal :message_empty, post(@hugo, nil).failure
    assert_equal :message_too_long, post(@hugo, "a" * 1001).failure
    assert post(@hugo, "a" * 1000).success?
  end

  test "an author's 251st message is refused while the other player can still write" do
    conversation = Game::Conversation.create!(trade_id: @trade.id, kind: "trade")
    rows = Array.new(Game::Conversations::PostMessage::MAX_MESSAGES_PER_AUTHOR) do |i|
      { token: "t#{i}".ljust(24, "x"), conversation_id: conversation.id, author_id: @hugo.id, body: "m", created_at: Time.current }
    end
    Game::Message.insert_all!(rows)

    assert_equal :too_many_messages, post(@hugo).failure
    assert post(@lea).success?
    assert_equal 251, Game::Message.count
  end

  test "a post that read the author before a ban committed is refused once the ban is visible" do
    stale = @hugo
    stale.class.where(id: stale.id).update_all(banned_at: Time.current)

    assert_equal :not_connected, post(stale).failure
    assert_equal 0, Game::Message.count
  end

  test "a player who is not in the trade is refused" do
    stranger = accounts_players(:administrator)
    make_friends(stranger, @hugo)

    assert_equal :trade_not_found, post(stranger).failure
    assert_equal :trade_not_found, Game::Conversations::PostMessage.new.call(player: @hugo, trade_token: "nope", body: "hi").failure
    assert_equal 0, Game::Message.count
  end

  test "a pair that is no longer connected cannot write" do
    unfriend!(@hugo, @lea)

    assert_equal :not_connected, post(@hugo).failure
    assert_equal 0, Game::Conversation.count
  end

  test "a banned player cannot write" do
    @hugo.update!(banned_at: Time.current)

    assert_equal :player_required, post(@hugo).failure
  end

  test "squadmates write as friends do, and the thread closes when one of them leaves and the trade is cancelled" do
    world = build_squad_world
    first, second = world.public_members.first(2)
    trade = open_trade(first, second)

    assert post(first, trade:).success?

    Game::Squads::LeaveSquad.new.call(player: second).value!

    assert_equal :trade_not_open, post(first, trade:).failure
    assert_equal "cancelled", trade.reload.status
    assert_equal 1, Game::Message.count
  end

  test "the participants of a trade conversation are its two players" do
    conversation = Game::Conversation.create!(trade_id: @trade.id, kind: "trade")

    assert_equal [ @hugo.id, @lea.id ].sort, Game::Conversations::Participants.for(conversation).map(&:id)
  end

  test "a hidden message is shown to its author and to nobody else" do
    message = post(@hugo).value!
    message.update!(hidden_at: Time.current, hidden_by: "ban")
    row = Game::TradesOf.find(@lea, @trade.token)

    assert_empty Game::Conversations::TradeThread.for(@lea, row).lines
    assert_equal [ message.token ], Game::Conversations::TradeThread.for(@hugo, Game::TradesOf.find(@hugo, @trade.token)).lines.map(&:token)
  end
end
