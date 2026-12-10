require "test_helper"
require_relative "../../app/domains/accounts/test/support/player_lookups"
require_relative "../../app/domains/accounts/test/support/presence_records"

class PlayerStreamChannelTest < ActionCable::Channel::TestCase
  include PlayerLookups
  include PresenceRecords

  setup do
    @player = accounts_players(:player)
  end

  def signed(*streamables) = Turbo::StreamsChannel.signed_stream_name(streamables)

  test "a player subscribes to their own stream in each locale" do
    stub_connection current_player: @player

    %i[en fr].each do |locale|
      subscribe signed_stream_name: signed(*PlayerStream.streamables(@player, locale))

      assert subscription.confirmed?
      assert_has_stream PlayerStream.name(@player, locale)
    end
  end

  test "another player's stream is refused" do
    stub_connection current_player: @player

    subscribe signed_stream_name: signed(*PlayerStream.streamables(accounts_players(:moderator), :en))

    assert subscription.rejected?
  end

  test "a visitor is refused a private stream" do
    stub_connection current_player: nil

    subscribe signed_stream_name: signed(*PlayerStream.streamables(@player, :en))

    assert subscription.rejected?
  end

  test "a name made before the key rotated is refused" do
    old = signed(*PlayerStream.streamables(@player, :en))
    @player.update!(stream_key: new_stream_key)
    stub_connection current_player: @player.reload

    subscribe signed_stream_name: old

    assert subscription.rejected?
  end

  test "an unsigned or tampered name is refused" do
    stub_connection current_player: @player

    subscribe signed_stream_name: PlayerStream.name(@player, :en)

    assert subscription.rejected?
  end

  def subscribe_own(player = @player) = subscribe(signed_stream_name: signed(*PlayerStream.streamables(player, :en)))

  test "subscribing opens a presence leased for 5 minutes" do
    stub_connection current_player: @player
    travel_to(Time.utc(2026, 12, 9, 12)) do
      assert_difference -> { presence_count(@player) }, 1 do
        subscribe_own
      end

      assert_equal Time.current + 5.minutes, presence_expiry(@player)
      assert Accounts::ReachablePlayerIds.reachable?(@player)
    end
  end

  test "a rejected subscription writes nothing" do
    stub_connection current_player: @player

    assert_no_difference -> { presence_count } do
      subscribe signed_stream_name: signed(*PlayerStream.streamables(accounts_players(:moderator), :en))
    end
    assert subscription.rejected?
  end

  test "a 2 minute timer renews the lease and leaving closes the presence" do
    stub_connection current_player: @player
    renew, options = PlayerStreamChannel.periodic_timers.sole
    assert_equal 2.minutes, options[:every]

    travel_to(Time.utc(2026, 12, 9, 12)) do
      subscribe_own
      travel 2.minutes
      subscription.instance_exec(&renew)
      assert_equal Time.current + 5.minutes, sole_presence_expiry

      unsubscribe
      assert_equal 0, presence_count
      assert_not Accounts::ReachablePlayerIds.reachable?(@player)
    end
  end

  test "closing one of two tabs keeps the player reachable" do
    stub_connection current_player: @player
    Accounts::OpenPresence.new.call(player_id: @player.id, token: "other-tab").value!
    subscribe_own
    assert_equal 2, presence_count(@player)

    unsubscribe

    assert_equal [ "other-tab" ], presence_tokens
    assert Accounts::ReachablePlayerIds.reachable?(@player)
  end
end
