module Game
  module DailyPixel
    module DayNumbers
      CACHE_FOR = 1.minute

      Numbers = Data.define(:found_at, :failed) do
        def players = found_at.sum + failed
        def peak = [ *found_at, failed ].max
      end

      def self.call(puzzle_token:, player: nil, now: Time.current)
        puzzle = PixelPuzzle.find_by(token: puzzle_token)
        return Numbers.new(found_at: Array.new(PixelPlay::ATTEMPTS, 0), failed: 0) unless puzzle

        return count(puzzle) if just_finished?(puzzle, player, now)

        Rails.cache.fetch([ "daily-pixel-numbers", puzzle_token ], expires_in: CACHE_FOR) { count(puzzle) }
      end

      def self.count(puzzle)
        finished = PixelPlay.where(puzzle_id: puzzle.id).where.not(finished_at: nil)
        found = finished.where.not(found_at: nil).group("cardinality(card_season_ids)").count
        Numbers.new(found_at: (1..PixelPlay::ATTEMPTS).map { found.fetch(it, 0) }, failed: finished.where(found_at: nil).count)
      end
      private_class_method :count

      def self.just_finished?(puzzle, player, now)
        return false unless player

        PixelPlay.where(puzzle_id: puzzle.id, player_id: player.id).where(finished_at: (now - CACHE_FOR)..).exists?
      end
      private_class_method :just_finished?
    end
  end
end
