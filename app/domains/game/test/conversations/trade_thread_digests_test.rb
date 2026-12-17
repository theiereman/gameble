require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"

class Game::Conversations::TradeThreadDigestsTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    make_friends(@hugo, @lea)
    make_friends(@hugo, @max)
    @trade = open_trade(@lea)
    @quiet = open_trade(@max)
  end

  def open_trade(friend) = create_trade_row!(@hugo, friend, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)

  def post(player, body, trade = @trade) = Game::Conversations::PostMessage.new.call(player:, trade_token: trade.token, body:).value!

  def digests(player = @hugo) = Game::Conversations::TradeThreadDigests.call(player, [ @trade.id, @quiet.id ])

  test "each thread counts the other player's unread messages and names its newest message; a trade without one is left out" do
    post(@lea, "first")
    post(@hugo, "mine")
    post(@lea, "newest")

    digest = digests.fetch(@trade.id)
    assert_equal [ 2, "newest", false ], [ digest.unread, digest.last.body, digest.last.own ]
    assert_not digests.key?(@quiet.id)
    assert_equal [ 1, "newest", true ], digests(@lea).fetch(@trade.id).then { [ it.unread, it.last.body, it.last.own ] }
  end

  test "reading the thread clears its count, and a hidden message is neither counted nor shown" do
    post(@lea, "first")
    Game::Conversations::MarkConversationRead.new.call(player: @hugo, trade_token: @trade.token).value!
    post(@lea, "hidden").update!(hidden_at: Time.current, hidden_by: "staff")

    digest = digests.fetch(@trade.id)
    assert_equal [ 0, "first" ], [ digest.unread, digest.last.body ]
  end

  test "no trade or no player reads nothing" do
    assert_empty Game::Conversations::TradeThreadDigests.call(@hugo, [])
    assert_empty Game::Conversations::TradeThreadDigests.call(nil, [ @trade.id ])
  end
end
