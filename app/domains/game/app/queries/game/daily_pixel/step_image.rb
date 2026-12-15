module Game
  module DailyPixel
    # The PNG of a step of today's puzzle, or nothing for another puzzle, an unknown token or a step the clock has not reached.
    module StepImage
      Image = Data.define(:png, :next_change)

      def self.call(puzzle_token:, step_token:, now: Time.current)
        return unless puzzle_token.is_a?(String) && puzzle_token.present?

        puzzle = PixelPuzzle.find_by(token: puzzle_token, puzzle_date: now.utc.to_date)
        image = puzzle && Catalog::PixelStepImage.call(card_season_id: puzzle.card_season_id, token: step_token)
        return if image.nil? || image.step > Clock.step(now, puzzle.puzzle_date)

        Image.new(png: image.png, next_change: Clock.next_change(now, puzzle.puzzle_date))
      end
    end
  end
end
