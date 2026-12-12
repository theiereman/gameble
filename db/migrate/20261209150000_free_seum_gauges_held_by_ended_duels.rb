# A duel that ended before it started or without a shot kept its gauge held; no row comes back on the way down.
class FreeSeumGaugesHeldByEndedDuels < ActiveRecord::Migration[8.1]
  def up
    safety_assured do
      execute <<~SQL.squish
        UPDATE game_duel_seum SET held_by_id = NULL
        WHERE held_by_id IN (SELECT id FROM game_duels WHERE state <> 'active')
      SQL
      execute <<~SQL.squish
        UPDATE game_duel_seats SET seum_ready = FALSE
        WHERE seum_ready AND duel_id IN (SELECT id FROM game_duels WHERE state <> 'active')
      SQL
    end
  end

  def down
  end
end
