# A player's game on a day's puzzle: the card-seasons answered in order, when the game was found and when it ended.
class CreateGameDailyPixelPlays < ActiveRecord::Migration[8.1]
  def change
    create_table :game_daily_pixel_plays do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :puzzle, null: false, index: true, foreign_key: { to_table: :game_daily_pixels }
      t.bigint :card_season_ids, array: true, null: false, default: []
      t.datetime :found_at
      t.datetime :finished_at
      t.timestamps

      t.index %i[player_id puzzle_id], unique: true
      t.check_constraint "cardinality(card_season_ids) <= 5", name: "game_daily_pixel_plays_attempts_check"
    end
  end
end
