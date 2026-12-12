class RemoveOneDuelStatsPerWeekIndex < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    remove_index :game_feed_entries, :occurred_at, name: "index_game_feed_entries_one_duel_stats_per_week", unique: true,
      where: "kind = 'duel_stats'", algorithm: :concurrently
  end
end
