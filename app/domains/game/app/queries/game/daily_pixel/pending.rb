module Game
  module DailyPixel
    # The games of today's and tomorrow's puzzles whose steps are not all rendered yet.
    module Pending
      def self.call(now: Time.current)
        today = now.utc.to_date
        PixelPuzzle.where(puzzle_date: today..(today + 1)).order(:puzzle_date).pluck(:card_season_id)
          .reject { Catalog::PixelStepTokens.call(it) }
      end
    end
  end
end
