module Game
  class PixelPuzzle < ApplicationRecord
    self.table_name = "game_daily_pixels"

    has_secure_token :token, length: 24

    attr_readonly :puzzle_date, :season_id, :card_season_id, :lap

    def self.stream_name(id)
      "Game::PixelPuzzle$#{id}"
    end
  end
end
