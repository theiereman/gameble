class ValidateGameDuelStateChecks < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_duels, name: "game_duels_state_check"
    validate_check_constraint :game_duels, name: "game_duels_ended_check"
  end
end
