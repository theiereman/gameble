class ValidateGameFeedEntriesNominations < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_kind_check"
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_set_check"
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_duel_stats_check"
    validate_check_constraint :game_feed_entries, name: "game_feed_entries_nomination_check"
  end
end
