require "test_helper"

class Accounts::PresenceOperationsTest < ActiveSupport::TestCase
  setup do
    @player = accounts_players(:player)
    @now = Time.utc(2026, 12, 9, 15)
  end

  def open(token = "tab-1", player: @player, at: @now) = Accounts::OpenPresence.new.call(player_id: player.id, token:, at:).value!

  def publishing_nothing
    events = Rails.configuration.event_store.read.count
    yield
    assert_equal events, Rails.configuration.event_store.read.count
  end

  test "opening leases a presence for 5 minutes and publishes nothing" do
    publishing_nothing { open }

    assert_equal @now + 5.minutes, Accounts::Presence.sole.expires_at
  end

  test "renewing extends only the named connection" do
    open("tab-1")
    open("tab-2")

    publishing_nothing { Accounts::RenewPresence.new.call(token: "tab-1", at: @now + 2.minutes) }

    assert_equal @now + 7.minutes, Accounts::Presence.find_by!(token: "tab-1").expires_at
    assert_equal @now + 5.minutes, Accounts::Presence.find_by!(token: "tab-2").expires_at
  end

  test "closing deletes only the named connection" do
    open("tab-1")
    open("tab-2")

    publishing_nothing { assert_equal 1, Accounts::ClosePresence.new.call(token: "tab-1").value! }

    assert_equal [ "tab-2" ], Accounts::Presence.pluck(:token)
    assert_equal 0, Accounts::ClosePresence.new.call(token: "unknown").value!
  end

  test "purging drops the expired presences up to the limit" do
    open("old-1", at: @now - 10.minutes)
    open("old-2", at: @now - 10.minutes)
    open("live")

    assert_equal 1, Accounts::PurgePresences.new.call(now: @now, limit: 1).value!
    assert_equal 1, Accounts::PurgePresences.new.call(now: @now, limit: 10).value!
    assert_equal [ "live" ], Accounts::Presence.pluck(:token)
  end

  test "the cleanup job purges every expired presence" do
    3.times { |index| open("old-#{index}", at: 10.minutes.ago) }
    open("live", at: Time.current)

    Accounts::PurgePresencesJob.perform_now

    assert_equal [ "live" ], Accounts::Presence.pluck(:token)
  end

  test "deleting a player drops their presences" do
    open
    open("other", player: accounts_players(:moderator))

    Accounts::DeletePlayer.new.call(player: @player).value!

    assert_equal [ "other" ], Accounts::Presence.pluck(:token)
  end
end
