module Game
  module DailyPixel
    class Replace < ApplicationOperation
      def initialize(draw: Draw.new)
        super()
        @draw = draw
      end

      def call(card_season_id:, now: Time.current)
        transaction do
          puzzles = step unplayed(card_season_id, now.utc.to_date)
          dates = puzzles.map(&:puzzle_date)
          PixelPuzzle.where(id: puzzles.map(&:id)).delete_all
          step publish(DailyPixelReplaced.new(data: { card_season_id:, puzzle_dates: dates.map(&:to_s) }), stream_name: PixelPuzzle.stream_name(puzzles.first.id))
          dates.each { step @draw.call(date: it) }
          dates
        end
      end

      private

      def unplayed(card_season_id, today)
        puzzles = PixelPuzzle.where(card_season_id:, puzzle_date: today..).order(:puzzle_date).lock.to_a
        return Failure(:no_puzzle) if puzzles.empty?
        return Failure(:already_played) if PixelPlay.exists?(puzzle_id: puzzles.map(&:id))

        Success(puzzles)
      end
    end
  end
end
