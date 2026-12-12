require "test_helper"
require_relative "../../../../test/support/active_titles"
require_relative "../../accounts/test/support/player_records"

class Game::ChooseTitleDisplayTest < ActiveSupport::TestCase
  include ActiveTitles
  include PlayerRecords

  setup do
    @player = accounts_players(:player)
    @moderator = accounts_players(:moderator)
  end

  def choose(display, player: @player) = Game::ChooseTitleDisplay.new.call(player:, display:)

  def stored(player = @player) = Game::PlayerState.where(player_id: player.id).pick(:title_display)

  def events = Rails.configuration.event_store.read.of_type(Game::ProfileTitleChosen).to_a

  test "a member chooses no title, then their post again, and gets back what they now wear" do
    wear_post(@player)

    assert_nil choose("none").value!
    assert_equal "none", stored
    assert_equal Game::WornTitle::Post.new("archives", 2), choose("post").value!
    assert_equal "post", stored
  end

  test "a staff member chooses the staff title" do
    assert_equal Game::WornTitle::Staff.new("moderator"), choose("staff", player: @moderator).value!
    assert_equal "staff", stored(@moderator)
  end

  test "the choice creates the state row of a player who had none" do
    Game::PlayerState.where(player_id: @player.id).delete_all

    assert choose("none").success?
    assert_equal "none", stored
  end

  test "the choice publishes the player and the display" do
    choose("none")

    assert_equal [ { player_id: @player.id, display: "none" } ], events.map { it.data.symbolize_keys }
  end

  test "an unknown display is refused and changes nothing" do
    assert_equal :unknown_title, choose("bogus").failure
    assert_equal :unknown_title, choose(nil).failure
    assert_equal "post", stored
    assert_empty events
  end

  test "a player who is not staff cannot choose the staff title" do
    assert_equal :not_staff, choose("staff").failure
    assert_equal "post", stored
    assert_empty events
  end

  test "a missing player is refused" do
    assert_equal :player_required, choose("none", player: nil).failure
    assert_equal :player_required, choose("none", player: unsaved_player).failure
  end
end
