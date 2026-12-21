class AddSquadWarIndexToGameDuels < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_duels, :squad_war_id, where: "squad_war_id IS NOT NULL", algorithm: :concurrently
  end
end
