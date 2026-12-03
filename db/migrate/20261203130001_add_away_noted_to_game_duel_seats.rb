class AddAwayNotedToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :away_noted, :boolean, default: false, null: false
  end
end
