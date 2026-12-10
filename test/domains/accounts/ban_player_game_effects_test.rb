require "test_helper"
require_relative "../../support/bans"

class Accounts::BanPlayerGameEffectsTest < ActiveSupport::TestCase
  include Bans

  def befriend(first, second)
    low, high = [ first.id, second.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def with_failing_ban_handler
    handler = Game::Handlers::PlayerBanned
    original = handler.method(:call)
    handler.define_singleton_method(:call) { |_event| raise "the handler failed" }
    yield
  ensure
    handler.define_singleton_method(:call, original)
  end

  test "the ban drops the player's friendships and cancels their open trade through Game's handler" do
    friend = @administrator
    befriend(@target, friend)
    befriend(@moderator, friend)
    Game::Holding.create!(player_id: friend.id, card_season_id: @portal, quantity: 2)
    Game::Holding.create!(player_id: @target.id, card_season_id: @depths, quantity: 1)
    trade = Game::ProposeTrade.new.call(player: friend, recipient: @target, offer: { @portal => 1 }, request: { @depths => 1 }).value!

    ban.value!

    assert_equal "cancelled", trade.reload.status
    assert_equal 0, Game::Holding.find_by(player_id: friend.id, card_season_id: @portal).reserved
    assert_not Game::FriendshipBetween.call(@target, friend)
    assert Game::FriendshipBetween.call(@moderator, friend)
  end

  test "a handler that fails rolls the ban back, event included" do
    open = report(@target)

    with_failing_ban_handler do
      assert_raises(RuntimeError) { ban }
    end

    assert_not @target.reload.banned?
    assert_empty events(Accounts::PlayerBanned)
    assert_empty history
    assert_nil open.reload.handled_at
  end
end
