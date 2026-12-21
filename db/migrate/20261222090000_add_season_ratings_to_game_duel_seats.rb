class AddSeasonRatingsToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :rating_before, :integer
    add_column :game_duel_seats, :rating_after, :integer
  end
end
