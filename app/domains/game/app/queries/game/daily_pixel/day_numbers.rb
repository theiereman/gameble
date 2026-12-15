module Game
  module DailyPixel
    module DayNumbers
      Numbers = Data.define(:found_at, :failed) do
        def players = found_at.sum + failed
        def peak = [ *found_at, failed ].max
      end

      def self.call(puzzle_token:)
        puzzle = PixelPuzzle.find_by(token: puzzle_token)
        return Numbers.new(found_at: Array.new(PixelPlay::ATTEMPTS, 0), failed: 0) unless puzzle

        finished = PixelPlay.where(puzzle_id: puzzle.id).where.not(finished_at: nil)
        found = finished.where.not(found_at: nil).group("cardinality(card_season_ids)").count
        Numbers.new(found_at: (1..PixelPlay::ATTEMPTS).map { found.fetch(it, 0) }, failed: finished.where(found_at: nil).count)
      end
    end
  end
end
