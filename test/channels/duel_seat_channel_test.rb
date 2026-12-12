require "test_helper"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/shooting_duels"

class DuelSeatChannelTest < ActionCable::Channel::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    deck_of(@lea)
    @duel = start_practice(@lea)
  end

  def signed(*streamables) = Turbo::StreamsChannel.signed_stream_name(streamables)

  test "a player subscribes to their own seat in each locale" do
    stub_connection current_player: @lea

    %i[en fr].each do |locale|
      subscribe signed_stream_name: signed(*DuelStream.streamables(seat_of(@duel, :challenger).stream_key, locale))

      assert subscription.confirmed?
      assert_has_stream DuelStream.name(seat_of(@duel, :challenger).stream_key, locale)
    end
  end

  test "the bot's seat, another player and a visitor are refused" do
    stub_connection current_player: @lea
    subscribe signed_stream_name: signed(*DuelStream.streamables(seat_of(@duel, :opponent).stream_key, :en))
    assert subscription.rejected?

    stub_connection current_player: accounts_players(:moderator)
    subscribe signed_stream_name: signed(*DuelStream.streamables(seat_of(@duel, :challenger).stream_key, :en))
    assert subscription.rejected?

    stub_connection current_player: nil
    subscribe signed_stream_name: signed(*DuelStream.streamables(seat_of(@duel, :challenger).stream_key, :en))
    assert subscription.rejected?
  end

  test "an unsigned or malformed name is refused" do
    stub_connection current_player: @lea

    subscribe signed_stream_name: signed("duel", "not-a-key", "en")
    assert subscription.rejected?
    subscribe signed_stream_name: signed("duel", seat_of(@duel, :challenger).stream_key, "xx")
    assert subscription.rejected?
  end
end
