require "test_helper"
require_relative "../../support/presences"

class Accounts::ReachablePlayerIdsTest < ActiveSupport::TestCase
  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
    @now = Time.utc(2026, 12, 9, 15)
  end

  test "a player with a live presence is reachable, one without or with an expired one is not" do
    Presences.open(@player, expires_at: @now + 1.second)
    Presences.open(@other, expires_at: @now)

    assert_equal [ @player.id ], Accounts::ReachablePlayerIds.among([ @player.id, @other.id ], now: @now)
    assert Accounts::ReachablePlayerIds.reachable?(@player, now: @now)
    assert_not Accounts::ReachablePlayerIds.reachable?(@other, now: @now)
  end

  test "two tabs list the player once and an expired tab does not hide a live one" do
    Presences.open(@player, @player)
    Presences.open(@player, expires_at: @now - 1.hour)

    assert_equal [ @player.id ], Accounts::ReachablePlayerIds.among([ @player.id ], now: @now)
  end

  test "a removed player is not reachable" do
    banned = accounts_players(:banned)
    Presences.open(banned, @other)
    @other.update_columns(banned_at: Time.current)

    assert_empty Accounts::ReachablePlayerIds.among([ banned.id, @other.id ])
  end
end
