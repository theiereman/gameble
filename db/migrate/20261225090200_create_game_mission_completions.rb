class CreateGameMissionCompletions < ActiveRecord::Migration[8.1]
  def change
    create_table :game_mission_completions do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :mission, null: false
      t.date :period_start, null: false
      t.datetime :completed_at, null: false
      t.references :pack, index: { unique: true, where: "pack_id IS NOT NULL" }, foreign_key: { to_table: :game_packs }
      t.timestamps
      t.index [ :player_id, :mission, :period_start ], unique: true, name: "index_game_mission_completions_uniqueness"
    end
  end
end
