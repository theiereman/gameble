module Game
  module DailyPixel
    # Today's puzzle as the page shows it: its token, the token of the step the Paris clock allows now, and when it changes.
    module Current
      Frame = Data.define(:token, :date, :step, :step_token, :next_change)

      def self.call(now: Time.current)
        puzzle = PixelPuzzle.find_by(puzzle_date: now.utc.to_date)
        tokens = puzzle && Catalog::PixelStepTokens.call(puzzle.card_season_id)
        return unless tokens

        step = Clock.step(now, puzzle.puzzle_date)
        Frame.new(token: puzzle.token, date: puzzle.puzzle_date, step:, step_token: tokens.fetch(step), next_change: Clock.next_change(now, puzzle.puzzle_date))
      end
    end
  end
end
