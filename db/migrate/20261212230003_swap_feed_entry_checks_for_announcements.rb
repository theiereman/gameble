class SwapFeedEntryChecksForAnnouncements < ActiveRecord::Migration[8.1]
  def up
    %w[kind_v3 set_v3 player promotion nomination].each do |check|
      validate_check_constraint :game_feed_entries, name: "game_feed_entries_#{check}_check"
    end
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_kind_v2_check"
    remove_check_constraint :game_feed_entries, name: "game_feed_entries_set_v2_check"
    change_column_null :game_feed_entries, :player_id, true
  end

  def down
    safety_assured { change_column_null :game_feed_entries, :player_id, false }
    add_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale'",
      name: "game_feed_entries_kind_v2_check", validate: false
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict') = (card_season_id IS NULL) AND (kind = 'set' OR kind = 'verdict') = (rarity IS NULL)",
      name: "game_feed_entries_set_v2_check", validate: false
  end
end
