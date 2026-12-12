class AddSeenMoveNumberToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :seen_move_number, :integer, default: 0, null: false
  end
end
