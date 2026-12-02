class CreateGameDuelSeum < ActiveRecord::Migration[8.1]
  def change
    create_table :game_duel_seum do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :opponent, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :held_by, index: true, foreign_key: { to_table: :game_duels }
      t.integer :notches, limit: 2, null: false, default: 0
      t.timestamps

      t.index %i[player_id opponent_id], unique: true
      t.index :opponent_id
      t.check_constraint "notches BETWEEN 0 AND 3", name: "game_duel_seum_notches_check"
      t.check_constraint "player_id <> opponent_id", name: "game_duel_seum_pair_check"
    end
  end
end
