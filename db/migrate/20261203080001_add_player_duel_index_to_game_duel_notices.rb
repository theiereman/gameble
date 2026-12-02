class AddPlayerDuelIndexToGameDuelNotices < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_duel_notices, %i[player_id duel_id], unique: true, algorithm: :concurrently
  end
end
