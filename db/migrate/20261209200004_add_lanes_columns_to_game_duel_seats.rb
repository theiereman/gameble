class AddLanesColumnsToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :seen_turn, :integer, limit: 2, null: false, default: 0
    add_column :game_duel_seats, :clock_restarted_turn, :integer, limit: 2
    add_column :game_duel_seats, :recipe, :string
  end
end
