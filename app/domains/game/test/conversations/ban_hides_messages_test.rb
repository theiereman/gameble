require "test_helper"
require_relative "../support/friendships"
require_relative "../support/game_trades"

class Game::Conversations::BanHidesMessagesTest < ActiveSupport::TestCase
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
    @hello = post(@hugo, "hello")
    @answer = post(@lea, "answer")
    @staff_hidden = post(@lea, "staff hid this")
    @staff_hidden.update!(hidden_at: 1.day.ago, hidden_by: "staff")
  end

  def post(player, body) = Game::Conversations::PostMessage.new.call(player:, trade_token: @trade.token, body:).value!

  def visible_to(player) = Game::Message.shown_to(player).order(:id).pluck(:body)

  test "hiding marks the banned author's messages as hidden by the ban and the other player no longer sees them" do
    Game::Conversations::HideMessagesOfBannedPlayer.new.call(player: @lea).value!

    assert_equal [ "hello" ], visible_to(@hugo)
    assert_equal "ban", @answer.reload.hidden_by
    assert_equal "staff", @staff_hidden.reload.hidden_by
    assert_equal %w[hello answer], visible_to(@lea).first(2)
  end

  test "showing clears only what the ban hid" do
    Game::Conversations::HideMessagesOfBannedPlayer.new.call(player: @lea).value!

    Game::Conversations::ShowMessagesOfUnbannedPlayer.new.call(player: @lea).value!

    assert_equal %w[hello answer], visible_to(@hugo)
    assert_nil @answer.reload.hidden_at
    assert_equal "staff", @staff_hidden.reload.hidden_by
  end

  test "a banned author's messages leave the other player's bell count and come back on unban" do
    Game::Conversations::HideMessagesOfBannedPlayer.new.call(player: @lea).value!
    assert_empty Game::Conversations::UnreadMessages.call(@hugo, limit: 5)

    Game::Conversations::ShowMessagesOfUnbannedPlayer.new.call(player: @lea).value!
    assert_equal [ 1 ], Game::Conversations::UnreadMessages.call(@hugo, limit: 5).map(&:count)
  end

  test "the ban and the unban events do it through the handlers" do
    staff = accounts_players(:administrator)

    Accounts::BanPlayer.new.call(staff:, player: @lea, reason: "abuse").value!
    assert_equal [ "hello" ], visible_to(@hugo)

    Accounts::UnbanPlayer.new.call(staff:, player: @lea.reload).value!
    assert_equal %w[hello answer], visible_to(@hugo)
  end
end
