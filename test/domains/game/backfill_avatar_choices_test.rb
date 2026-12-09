require "test_helper"
require_relative "../../support/rake_tasks"

# Game::BackfillAvatarChoices: each player's count of published avatar choices is stored on their state, whether or not a
# state row existed, in one event per run. game:backfill_avatar_choices runs it.
class Game::BackfillAvatarChoicesTest < ActiveSupport::TestCase
  include RakeTasks

  setup do
    rake_task("game:backfill_avatar_choices")
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def choose(player, times)
    times.times { Rails.configuration.event_store.publish(Game::AvatarChosen.new(data: { player_id: player.id, avatar: "x" })) }
  end

  def choices(player) = Game::PlayerState.where(player_id: player.id).pick(:avatar_choices)

  def events = Rails.configuration.event_store.read.stream(Game::AvatarChoicesBackfilled::STREAM).to_a

  test "the events of each player are counted, with or without a state row, in one event" do
    Game::PlayerState.where(player_id: @other.id).delete_all
    choose(@player, 2)
    choose(@other, 1)

    assert_equal 2, Game::BackfillAvatarChoices.new.call.value!

    assert_equal 2, choices(@player)
    assert_equal 1, choices(@other)
    assert_equal 1, events.size
  end

  test "a second run changes nothing" do
    choose(@player, 3)
    Game::BackfillAvatarChoices.new.call.value!

    Game::BackfillAvatarChoices.new.call.value!

    assert_equal 3, choices(@player)
  end

  test "a player who never chose keeps zero" do
    Game::BackfillAvatarChoices.new.call.value!

    assert_equal 0, choices(@player).to_i
  end
end
