class CreateGameCustomSetFollows < ActiveRecord::Migration[8.1]
  def change
    create_table :game_custom_set_follows do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :custom_set, null: false, foreign_key: { to_table: :game_custom_sets, on_delete: :cascade }
      t.timestamps
      t.index [ :player_id, :custom_set_id ], unique: true
    end
  end
end
