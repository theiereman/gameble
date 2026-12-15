class AddCapsulePackIndexToGameDailyPixelPlays < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_daily_pixel_plays, :capsule_pack_id, unique: true, where: "capsule_pack_id IS NOT NULL",
      name: "index_game_daily_pixel_plays_on_capsule_pack_id", algorithm: :concurrently
  end
end
