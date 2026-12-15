module Game
  module DailyPixel
    module Pending
      def self.call(now: Time.current)
        today = now.utc.to_date
        PixelPuzzle.where(puzzle_date: today..(today + 1)).order(:puzzle_date).pluck(:card_season_id)
          .reject { Catalog::PixelStepTokens.stored(it) }
      end
    end
  end
end
