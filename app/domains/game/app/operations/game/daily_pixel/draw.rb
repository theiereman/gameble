module Game
  module DailyPixel
    class Draw < ApplicationOperation
      ATTEMPTS = 3

      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      def call(date:)
        existing = PixelPuzzle.find_by(puzzle_date: date)
        return existing if existing

        season = step published_season
        pool = step pool_of(season)
        draw_with_retries(date, season, pool)
      end

      private

      def published_season
        season = Catalog::PublishedSeason.call
        season ? Success(season) : Failure(:no_season)
      end

      def pool_of(season)
        pool = Catalog::DailyPixelPool.call(season.id)
        pool.empty? ? Failure(:empty_pool) : Success(pool)
      end

      # Two draws at once can pick the same game; the unique indexes refuse one and it picks again.
      def draw_with_retries(date, season, pool)
        attempts = 0
        begin
          step Success(draw(date, season, pool))
        rescue ActiveRecord::RecordNotUnique
          existing = PixelPuzzle.find_by(puzzle_date: date)
          return existing if existing

          attempts += 1
          retry if attempts < ATTEMPTS
          raise
        end
      end

      def draw(date, season, pool)
        transaction do
          lap = PixelPuzzle.where(season_id: season.id).maximum(:lap) || 1
          bag = pool - PixelPuzzle.where(season_id: season.id, lap:).pluck(:card_season_id)
          lap, bag = lap + 1, pool if bag.empty?
          puzzle = PixelPuzzle.create!(puzzle_date: date, season_id: season.id, card_season_id: bag.sample(random: @random), lap:, drawn_at: Time.current)
          step publish(DailyPixelDrawn.new(data: { puzzle_id: puzzle.id, puzzle_date: date.to_s }), stream_name: PixelPuzzle.stream_name(puzzle.id))
          puzzle
        end
      end
    end
  end
end
