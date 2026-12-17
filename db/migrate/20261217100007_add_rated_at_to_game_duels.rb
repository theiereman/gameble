class AddRatedAtToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duels, :rated_at, :datetime
  end
end
