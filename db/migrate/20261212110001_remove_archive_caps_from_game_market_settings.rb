class RemoveArchiveCapsFromGameMarketSettings < ActiveRecord::Migration[8.1]
  WINDOW_DAYS = { rare: 1, epic: 7, legendary: 7 }.freeze

  def change
    WINDOW_DAYS.each do |rarity, window_days|
      { "archive_cap_#{rarity}" => 1, "archive_cap_window_days_#{rarity}" => window_days }.each do |column, default|
        remove_check_constraint :game_market_settings, "#{column} >= 1", name: "game_market_settings_#{column}_check"
        safety_assured { remove_column :game_market_settings, column, :bigint, null: false, default: }
      end
    end
  end
end
