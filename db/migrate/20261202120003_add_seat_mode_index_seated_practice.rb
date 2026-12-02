class AddSeatModeIndexSeatedPractice < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_duel_seats, :player_id, unique: true, where: "status = 'seated' AND mode = 'practice'",
      name: "index_game_duel_seats_on_player_id_seated_practice", algorithm: :concurrently
  end
end
