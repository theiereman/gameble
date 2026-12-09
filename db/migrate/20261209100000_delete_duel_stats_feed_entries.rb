# Their reactions and reaction notices go with them (on delete cascade); the way down restores no row.
class DeleteDuelStatsFeedEntries < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute "DELETE FROM game_feed_entries WHERE kind = 'duel_stats'" }
  end

  def down
  end
end
