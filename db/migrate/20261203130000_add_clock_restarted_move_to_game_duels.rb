class AddClockRestartedMoveToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duels, :clock_restarted_move, :integer
  end
end
