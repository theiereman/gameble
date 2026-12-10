require "test_helper"
require_relative "../../support/bans"
require_relative "../../../app/domains/game/test/support/friendships"
require_relative "../../../app/domains/game/test/support/holdings"
require_relative "../../../app/domains/game/test/support/ban_handler_failure"
require "support/published_events"
require_relative "../../../app/domains/accounts/test/support/moderation_records"

class Accounts::BanPlayerGameEffectsTest < ActiveSupport::TestCase
  include Bans
  include Friendships
  include Holdings
  include BanHandlerFailure
  include PublishedEvents
  include ModerationRecords

  def befriend(first, second)
    make_friends(first, second)
  end

  test "the ban drops the player's friendships and cancels their open trade through Game's handler" do
    friend = @administrator
    befriend(@target, friend)
    befriend(@moderator, friend)
    hold(friend, @portal, 2)
    hold(@target, @depths)
    trade = Game::ProposeTrade.new.call(player: friend, recipient: @target, offer: { @portal => 1 }, request: { @depths => 1 }).value!

    ban.value!

    assert_equal "cancelled", trade.reload.status
    assert_equal 0, reserved_copies_of(friend, @portal)
    assert_not Game::FriendshipBetween.call(@target, friend)
    assert Game::FriendshipBetween.call(@moderator, friend)
  end

  test "a handler that fails rolls the ban back, event included" do
    open = report(@target)

    with_failing_ban_handler do
      assert_raises(RuntimeError) { ban }
    end

    assert_not @target.reload.banned?
    assert_empty events_of_type(Accounts::PlayerBanned)
    assert_empty history
    assert_nil open.reload.handled_at
  end
end
