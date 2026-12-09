class AddFeedEntryChecksWithoutDuelStats < ActiveRecord::Migration[8.1]
  KINDS = %w[pull discovery trade repost set verdict sale].freeze

  def change
    add_check_constraint :game_feed_entries, KINDS.map { "kind = '#{it}'" }.join(" OR "),
      name: "game_feed_entries_kind_v2_check", validate: false
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict') = (card_season_id IS NULL) AND (kind = 'set' OR kind = 'verdict') = (rarity IS NULL)",
      name: "game_feed_entries_set_v2_check", validate: false
    add_check_constraint :game_feed_entries, "player_id IS NOT NULL", name: "game_feed_entries_player_id_null", validate: false
  end
end
