require "test_helper"

# What the alpha left behind is gone, and the columns still waiting for their drop are invisible to the models.
class Game::ContractedAlphaSchemaTest < ActiveSupport::TestCase
  def connection = ActiveRecord::Base.connection

  test "the duel stats and feature flags tables are gone" do
    assert_not connection.table_exists?(:game_duel_stats)
    assert_not connection.table_exists?(:game_feature_flags)
  end

  test "the feed holds no duel stats kind, check or index, and only announcements may lack a player" do
    assert_not connection.index_name_exists?(:game_feed_entries, "index_game_feed_entries_one_duel_stats_per_week")
    assert(connection.check_constraints(:game_feed_entries).none? { it.expression.include?("duel_stats") })
    assert_includes connection.check_constraints(:game_feed_entries).map(&:name), "game_feed_entries_player_check"
    assert_not_includes Game::FeedEntry::KINDS, "duel_stats"
  end

  test "a duel ignores practice and bot_archetype, and a feed entry ignores moves" do
    assert_includes Game::Duel.ignored_columns, "practice"
    assert_includes Game::Duel.ignored_columns, "bot_archetype"
    assert_not_includes Game::Duel.column_names, "practice"
    assert_includes Game::FeedEntry.ignored_columns, "moves"
    assert_not_includes Game::FeedEntry.column_names, "moves"
  end
end
