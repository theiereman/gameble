module Game
  class PixelPlay < ApplicationRecord
    self.table_name = "game_daily_pixel_plays"

    ATTEMPTS = 5

    belongs_to :puzzle, class_name: "Game::PixelPuzzle"

    attr_readonly :player_id, :puzzle_id

    def finished? = finished_at.present?
  end
end
