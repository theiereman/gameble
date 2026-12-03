# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class SwapGameDuelsDeadlineIndex < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_index :game_duels, :move_deadline_at, where: "(state::text = 'challenged'::text OR state::text = 'accepted'::text OR state::text = 'active'::text)",
      name: "index_game_duels_on_open_move_deadline_at", algorithm: :concurrently
    remove_index :game_duels, name: "index_game_duels_on_move_deadline_at", algorithm: :concurrently
  end

  def down
    add_index :game_duels, :move_deadline_at, where: "state = 'challenged' OR state = 'active'",
      name: "index_game_duels_on_move_deadline_at", algorithm: :concurrently
    remove_index :game_duels, name: "index_game_duels_on_open_move_deadline_at", algorithm: :concurrently
  end
end
