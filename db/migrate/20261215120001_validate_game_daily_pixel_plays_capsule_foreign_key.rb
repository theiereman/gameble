class ValidateGameDailyPixelPlaysCapsuleForeignKey < ActiveRecord::Migration[8.1]
  def change
    validate_foreign_key :game_daily_pixel_plays, column: :capsule_pack_id
  end
end
