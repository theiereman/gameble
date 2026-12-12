class ValidateGameDuelSeatsLanesChecks < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_duel_seats, name: "game_duel_seats_seen_turn_check"
    validate_check_constraint :game_duel_seats, name: "game_duel_seats_clock_restarted_turn_check"
    validate_check_constraint :game_duel_seats, name: "game_duel_seats_recipe_check"
  end
end
