module Game
  module DailyPixel
    module Progress
      Attempt = Data.define(:title, :hit)
      Reveal = Data.define(:title, :studio, :year, :rarity, :cover)
      PixelGame = Data.define(:attempts, :state, :found_at, :reveal, :tried_card_ids) do
        def finished? = state != :playing
        def left = PixelPlay::ATTEMPTS - attempts.size
        def slots = attempts + [ nil ] * left
      end

      def self.call(player:, puzzle_token:, locale:)
        puzzle = PixelPuzzle.find_by(token: puzzle_token)
        return unless puzzle

        play = PixelPlay.find_by(player_id: player.id, puzzle_id: puzzle.id)
        tried = play ? play.card_season_ids : []
        views = Catalog::CardViews.call(tried + [ puzzle.card_season_id ], locale:)
        answer = views[puzzle.card_season_id]
        attempts = tried.filter_map { views[it] }.map { Attempt.new(title: it.title, hit: it.card_id == answer&.card_id) }
        state = state_of(play)

        PixelGame.new(attempts:, state:, found_at: play&.found_at, reveal: (reveal_of(answer) if state != :playing),
          tried_card_ids: tried.filter_map { views[it]&.card_id })
      end

      def self.state_of(play)
        return :playing unless play&.finished?

        play.found_at ? :found : :failed
      end
      private_class_method :state_of

      def self.reveal_of(view)
        Reveal.new(title: view.title, studio: view.publisher, year: view.year, rarity: view.rarity, cover: view.image_url)
      end
      private_class_method :reveal_of
    end
  end
end
