# The day's puzzle: one row per UTC day, the card-season drawn from the season's bag and the lap of that bag.
class CreateGameDailyPixels < ActiveRecord::Migration[8.1]
  def change
    create_table :game_daily_pixels do |t|
      t.date :puzzle_date, null: false, index: { unique: true }
      t.references :season, null: false, foreign_key: { to_table: :catalog_seasons }
      t.references :card_season, null: false, index: false, foreign_key: { to_table: :catalog_card_seasons }
      t.integer :lap, null: false
      t.string :token, null: false, index: { unique: true }
      t.datetime :drawn_at, null: false
      t.timestamps

      t.index %i[season_id lap card_season_id], unique: true
      t.check_constraint "lap >= 1", name: "game_daily_pixels_lap_check"
    end
  end
end
