class AddCapsuleToGameDailyPixelPlays < ActiveRecord::Migration[8.1]
  def change
    add_column :game_daily_pixel_plays, :capsule_pack_id, :bigint
    add_column :game_daily_pixel_plays, :capsule_odds, :jsonb
    add_foreign_key :game_daily_pixel_plays, :game_packs, column: :capsule_pack_id, validate: false
  end
end
