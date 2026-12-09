class SwapFeedEntryChecksWithoutDuelStats < ActiveRecord::Migration[8.1]
  def up
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_kind_v2_check"
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_set_v2_check"
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_player_id_null"
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_kind_check"
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_set_check"
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_duel_stats_check"
    change_column_null :game_feed_entries, :player_id, false
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_player_id_null"
  end

  def down
    add_check_constraint :game_feed_entries, "player_id IS NOT NULL", name: "game_feed_entries_player_id_null", validate: false
    change_column_null :game_feed_entries, :player_id, true
    add_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale' " \
      "OR kind = 'duel_stats'",
      name: "game_feed_entries_kind_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats') = (card_season_id IS NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats') = (rarity IS NULL)",
      name: "game_feed_entries_set_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'duel_stats') = (player_id IS NULL) AND (kind = 'duel_stats') = (moves IS NOT NULL)",
      name: "game_feed_entries_duel_stats_check"
  end
end
