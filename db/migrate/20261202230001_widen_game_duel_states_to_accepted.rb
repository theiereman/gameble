# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class WidenGameDuelStatesToAccepted < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :game_duels, name: "game_duels_state_check"
    remove_check_constraint :game_duels, name: "game_duels_ended_check"
    add_check_constraint :game_duels, "(state::text = 'challenged'::text OR state::text = 'accepted'::text OR state::text = 'cancelled'::text OR state::text = 'refused'::text OR state::text = 'lapsed'::text OR state::text = 'active'::text OR state::text = 'finished'::text)",
      name: "game_duels_state_check", validate: false
    add_check_constraint :game_duels, "((state::text = 'challenged'::text OR state::text = 'accepted'::text OR state::text = 'active'::text)) = (ended_at IS NULL)",
      name: "game_duels_ended_check", validate: false
  end

  def down
    remove_check_constraint :game_duels, name: "game_duels_state_check"
    remove_check_constraint :game_duels, name: "game_duels_ended_check"
    add_check_constraint :game_duels, "(state::text = 'challenged'::text OR state::text = 'cancelled'::text OR state::text = 'refused'::text OR state::text = 'lapsed'::text OR state::text = 'active'::text OR state::text = 'finished'::text)", name: "game_duels_state_check"
    add_check_constraint :game_duels, "(state = 'challenged' OR state = 'active') = (ended_at IS NULL)", name: "game_duels_ended_check"
  end
end
