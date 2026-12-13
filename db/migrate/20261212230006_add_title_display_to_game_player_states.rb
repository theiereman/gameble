class AddTitleDisplayToGamePlayerStates < ActiveRecord::Migration[8.1]
  def change
    add_column :game_player_states, :title_display, :string, default: "post", null: false
    add_check_constraint :game_player_states, "title_display = 'post' OR title_display = 'none' OR title_display = 'staff'",
      name: "game_player_states_title_display_check", validate: false
  end
end
