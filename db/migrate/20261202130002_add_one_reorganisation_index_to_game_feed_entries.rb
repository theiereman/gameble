class AddOneReorganisationIndexToGameFeedEntries < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_feed_entries, :kind, unique: true, where: "kind = 'reorganisation'",
      name: "index_game_feed_entries_one_reorganisation", algorithm: :concurrently
  end
end
