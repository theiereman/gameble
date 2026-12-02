class AddGameDecksCreatedAtToGamePlayerStates < ActiveRecord::Migration[8.1]
  def change
    add_column :game_player_states, :game_decks_created_at, :datetime
  end
end
