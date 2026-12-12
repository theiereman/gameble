class AddGameDuelSeatsLanesChecks < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :game_duel_seats, "seen_turn >= 0 AND seen_turn <= 4", name: "game_duel_seats_seen_turn_check", validate: false
    add_check_constraint :game_duel_seats, "clock_restarted_turn IS NULL OR (clock_restarted_turn >= 1 AND clock_restarted_turn <= 4)",
      name: "game_duel_seats_clock_restarted_turn_check", validate: false
    add_check_constraint :game_duel_seats, "recipe IS NULL OR (recipe::text = 'stars'::text OR recipe::text = 'cults'::text OR recipe::text = 'balanced'::text)",
      name: "game_duel_seats_recipe_check", validate: false
  end
end
