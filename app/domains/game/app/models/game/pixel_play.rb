module Game
  class PixelPlay < ApplicationRecord
    self.table_name = "game_daily_pixel_plays"

    ATTEMPTS = 5

    belongs_to :puzzle, class_name: "Game::PixelPuzzle"

    attr_readonly :player_id, :puzzle_id

    def self.odds_by_pack(packs)
      ids = packs.select(&:pixel?).map(&:id)
      return {} if ids.empty?

      where(capsule_pack_id: ids).to_h { [ it.capsule_pack_id, it.odds ] }
    end

    def finished? = finished_at.present?

    def odds = capsule_odds&.transform_keys(&:to_i)
  end
end
