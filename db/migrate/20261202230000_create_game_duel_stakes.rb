class CreateGameDuelStakes < ActiveRecord::Migration[8.1]
  def change
    create_table :game_duel_stakes do |t|
      t.references :duel, null: false, foreign_key: { to_table: :game_duels }, index: false
      t.string :side, null: false
      t.references :card_season, null: false, foreign_key: { to_table: :catalog_card_seasons }
      t.integer :quantity, null: false
      t.datetime :reserved_at
      t.timestamps

      t.index [ :duel_id, :side, :card_season_id ], unique: true
      t.check_constraint "side IN ('challenger', 'opponent')", name: "game_duel_stakes_side_check"
      t.check_constraint "quantity > 0", name: "game_duel_stakes_quantity_check"
    end
  end
end
