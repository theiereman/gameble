class DropAllModesInvitedSeatIndex < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    remove_index :game_duel_seats, :player_id, name: "index_game_duel_seats_on_invited_player_id", algorithm: :concurrently
  end

  def down
    add_index :game_duel_seats, :player_id, unique: true, where: "status = 'invited'", name: "index_game_duel_seats_on_invited_player_id", algorithm: :concurrently
  end
end
