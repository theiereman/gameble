module Game
  module DailyPixel
    module RecentDays
      DEFAULT_DAYS = 14
      ATTEMPTS = PixelPlay::ATTEMPTS

      Day = Data.define(:date, :players, :finders, :failures, :found_at) do
        def playing = players - finders - failures
      end

      def self.call(days: DEFAULT_DAYS)
        puzzles = PixelPuzzle.order(puzzle_date: :desc).limit(days).pluck(:id, :puzzle_date)
        return [] if puzzles.empty?

        ids = puzzles.map(&:first)
        plays = PixelPlay.where(puzzle_id: ids)
        players = plays.group(:puzzle_id).count
        failures = plays.where.not(finished_at: nil).where(found_at: nil).group(:puzzle_id).count
        found = plays.where.not(finished_at: nil).where.not(found_at: nil).group(:puzzle_id, "cardinality(card_season_ids)").count

        puzzles.map do |id, date|
          found_at = (1..ATTEMPTS).map { found.fetch([ id, it ], 0) }
          Day.new(date:, players: players.fetch(id, 0), finders: found_at.sum, failures: failures.fetch(id, 0), found_at:)
        end
      end
    end
  end
end
