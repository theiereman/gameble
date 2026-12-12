require "test_helper"
require "support/game_packs"

class Game::RebuildFortuneTest < ActiveSupport::TestCase
  include GamePacks

  setup { @player = accounts_players(:player) }

  def tallied_weeks
    Game::Fortune.where(player_id: @player.id).pluck(:week_start)
  end

  test "the tally is rebuilt from the opened packs, one row per week" do
    Game::Fortune.where(player_id: @player.id).delete_all
    opened_at = Time.utc(2026, 10, 7, 12)
    create_pack(@player, opened_at:)
    create_pack(@player, opened_at: opened_at + 1.hour)
    create_pack(@player, opened_at: opened_at + 8.days)
    create_pack(@player)

    result = Game::RebuildFortune.new.call(player: @player)

    assert_predicate result, :success?
    assert_equal [ Date.new(2026, 10, 5), Date.new(2026, 10, 12) ], tallied_weeks.compact.sort
    assert_equal 2, Game::Fortune.find_by!(player_id: @player.id, week_start: Date.new(2026, 10, 5)).regular_packs
  end

  test "rebuilding twice leaves the same rows, and drops rows no opened pack backs" do
    create_pack(@player, opened_at: Time.utc(2026, 10, 7, 12))
    Game::RebuildFortune.new.call(player: @player).value!
    rows = Game::Fortune.where(player_id: @player.id).order(:week_start).pluck(:week_start, :regular_packs)

    Game::Fortune.insert_all!([ { player_id: @player.id, week_start: Date.new(2026, 1, 5), regular_packs: 9, actual_points: 0, expected_points: 0,
      variance: 0, created_at: Time.current, updated_at: Time.current } ], record_timestamps: false)
    Game::RebuildFortune.new.call(player: @player).value!

    assert_equal rows, Game::Fortune.where(player_id: @player.id).order(:week_start).pluck(:week_start, :regular_packs)
  end

  test "a player with no opened pack ends with no row" do
    Game::RebuildFortune.new.call(player: @player).value!
    Game::Pack.where(player_id: @player.id).delete_all
    Game::RebuildFortune.new.call(player: @player).value!

    assert_empty tallied_weeks
  end

  test "something that is not a saved player is refused" do
    assert_equal Dry::Monads::Failure(:player_required), Game::RebuildFortune.new.call(player: nil)
  end
end
