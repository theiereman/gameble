class AddSquadWarIdToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duels, :squad_war_id, :bigint
  end
end
