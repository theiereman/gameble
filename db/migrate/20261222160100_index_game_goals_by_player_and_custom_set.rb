class IndexGameGoalsByPlayerAndCustomSet < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_goals, [ :player_id, :custom_set_id ], unique: true, where: "custom_set_id IS NOT NULL", algorithm: :concurrently
    add_index :game_goals, :custom_set_id, name: "index_game_goals_by_custom_set", where: "custom_set_id IS NOT NULL", algorithm: :concurrently
    remove_index :game_goals, :custom_set_id, name: "index_game_goals_on_custom_set_id", unique: true, where: "custom_set_id IS NOT NULL", algorithm: :concurrently
  end
end
