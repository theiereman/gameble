class AddServicesRebalancedAtToGamePlayerStates < ActiveRecord::Migration[8.1]
  def change
    add_column :game_player_states, :services_rebalanced_at, :datetime
  end
end
