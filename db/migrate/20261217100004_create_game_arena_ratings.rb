# A player's Elo in one duel season: everyone starts at 1200, and practice duels do not count.
class CreateGameArenaRatings < ActiveRecord::Migration[8.1]
  def change
    create_table :game_arena_ratings do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.integer :season, limit: 2, null: false
      t.integer :rating, null: false, default: 1200
      t.integer :wins, null: false, default: 0
      t.integer :losses, null: false, default: 0
      t.integer :draws, null: false, default: 0
      t.timestamps

      t.index %i[player_id season], unique: true
      t.index %i[season rating]
      t.check_constraint "season >= 1", name: "game_arena_ratings_season_check"
      t.check_constraint "wins >= 0 AND losses >= 0 AND draws >= 0", name: "game_arena_ratings_tally_check"
    end
  end
end
