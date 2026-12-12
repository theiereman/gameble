class ValidateGamePlayerStatesWornService < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_player_states, name: "game_player_states_worn_service_check"
  end
end
