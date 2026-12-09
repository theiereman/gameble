class CreateGameDuelPlacements < ActiveRecord::Migration[8.1]
  def change
    create_table :game_duel_placements do |t|
      t.references :duel, null: false, foreign_key: { to_table: :game_duels }, index: false
      t.integer :turn, limit: 2, null: false
      t.string :role, null: false
      t.integer :position, limit: 2, null: false
      t.integer :card_index, limit: 2
      t.integer :lane, limit: 2
      t.datetime :created_at, null: false

      t.index %i[duel_id turn role position], unique: true
      t.index %i[duel_id role card_index], unique: true

      t.check_constraint "turn >= 1 AND turn <= 4", name: "game_duel_placements_turn_check"
      t.check_constraint "role::text = 'challenger'::text OR role::text = 'opponent'::text", name: "game_duel_placements_role_check"
      t.check_constraint "position >= 1 AND position <= 3", name: "game_duel_placements_position_check"
      t.check_constraint "card_index IS NULL OR card_index >= 0 AND card_index <= 11", name: "game_duel_placements_card_index_check"
      t.check_constraint "lane IS NULL OR lane >= 1 AND lane <= 3", name: "game_duel_placements_lane_check"
      t.check_constraint "(card_index IS NULL) = (lane IS NULL) AND (card_index IS NOT NULL OR position = 1)", name: "game_duel_placements_no_card_check"
    end
  end
end
