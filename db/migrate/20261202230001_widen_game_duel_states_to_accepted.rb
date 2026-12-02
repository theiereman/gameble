class WidenGameDuelStatesToAccepted < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :game_duels, name: "game_duels_state_check"
    remove_check_constraint :game_duels, name: "game_duels_ended_check"
    add_check_constraint :game_duels, "state IN ('challenged', 'accepted', 'cancelled', 'refused', 'lapsed', 'active', 'finished')",
      name: "game_duels_state_check", validate: false
    add_check_constraint :game_duels, "(state IN ('challenged', 'accepted', 'active')) = (ended_at IS NULL)",
      name: "game_duels_ended_check", validate: false
  end

  def down
    remove_check_constraint :game_duels, name: "game_duels_state_check"
    remove_check_constraint :game_duels, name: "game_duels_ended_check"
    add_check_constraint :game_duels, "state IN ('challenged', 'cancelled', 'refused', 'lapsed', 'active', 'finished')", name: "game_duels_state_check"
    add_check_constraint :game_duels, "(state = 'challenged' OR state = 'active') = (ended_at IS NULL)", name: "game_duels_ended_check"
  end
end
