require "test_helper"
require_relative "../../support/game_packs"

class Game::RecordPastAvatarChoicesTest < ActiveSupport::TestCase
  include GamePacks

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def publish_choice(player, avatar = "novice")
    event = Game::AvatarChosen.new(data: { player_id: player.id, avatar: })
    Rails.configuration.event_store.publish(event, stream_name: Game::Operation.stream_name(player.id))
    event
  end

  def record(player) = Game::RecordPastAvatarChoices.new.call(player:)

  def rows(player) = Game::AvatarChoice.where(player_id: player.id)

  test "one row per stored choice of the player, none for another player" do
    events = [ publish_choice(@player), publish_choice(@player, "oracle") ]
    publish_choice(@other)

    assert_equal 2, record(@player).value!
    assert_equal events.map(&:event_id).sort, rows(@player).pluck(:event_id).sort
    assert_equal 0, rows(@other).count
  end

  test "a rerun adds nothing" do
    publish_choice(@player)
    record(@player)

    assert_no_difference -> { rows(@player).count } do
      assert_equal 0, record(@player).value!
    end
  end

  test "a choice already stored live is not duplicated" do
    publish_choice(@player)
    live = Game::AvatarChosen.new(data: { player_id: @player.id, avatar: "novice" })
    Game::AvatarChoice.create!(player_id: @player.id, event_id: live.event_id, avatar: "novice", created_at: Time.current)
    Rails.configuration.event_store.publish(live, stream_name: Game::Operation.stream_name(@player.id))

    assert_equal 1, record(@player).value!
    assert_equal 2, rows(@player).count
  end

  test "it publishes one event for the player" do
    publish_choice(@player)
    record(@player)

    assert_equal [ { player_id: @player.id, recorded: 1 } ], game_events(@player, Game::PastAvatarChoicesRecorded).map(&:data)
  end

  test "the job walks the players with choices" do
    publish_choice(@player)
    publish_choice(@other)
    Game::RecordPastAvatarChoicesJob.perform_now

    assert_equal 1, rows(@player).count
    assert_equal 1, rows(@other).count
  end
end
