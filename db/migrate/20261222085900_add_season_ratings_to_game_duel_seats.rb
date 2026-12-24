class AddSeasonRatingsToGameDuelSeats < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duel_seats, :rating_before, :integer, if_not_exists: true
    add_column :game_duel_seats, :rating_after, :integer, if_not_exists: true
  end
end
