class AddAvatarAnimatedToGamePlayerStates < ActiveRecord::Migration[8.1]
  def change
    add_column :game_player_states, :avatar_animated, :boolean, default: false, null: false
  end
end
