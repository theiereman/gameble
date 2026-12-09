class AddAvatarChoicesToGamePlayerStates < ActiveRecord::Migration[8.1]
  def change
    add_column :game_player_states, :avatar_choices, :integer, null: false, default: 0
  end
end
