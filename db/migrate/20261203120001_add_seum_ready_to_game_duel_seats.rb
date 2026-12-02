class AddSeumReadyToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :seum_ready, :boolean, default: false, null: false
  end
end
