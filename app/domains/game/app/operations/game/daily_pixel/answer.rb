module Game
  module DailyPixel
    class Answer < Operation
      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      def call(player:, puzzle_token:, slug:, season_number:, now: Time.current)
        player = step require_player(player)
        puzzle = step todays_puzzle(puzzle_token, now)
        step rendered(puzzle)
        answer_id = step published_card_season(slug, season_number)

        transaction do
          step lock_bank(player)
          play = step locked_play(player, puzzle)
          step playing(play)
          cards = card_ids(play.card_season_ids + [ answer_id, puzzle.card_season_id ])
          step untried(play, cards, answer_id)
          record(play, puzzle, cards, answer_id, now)
        end
      end

      private

      def todays_puzzle(token, now)
        puzzle = token.is_a?(String) ? PixelPuzzle.find_by(token:) : nil
        puzzle && puzzle.puzzle_date == now.utc.to_date ? Success(puzzle) : Failure(:not_today)
      end

      def rendered(puzzle)
        Catalog::PixelStepTokens.call(puzzle.card_season_id) ? Success() : Failure(:not_ready)
      end

      def published_card_season(slug, season_number)
        number = Integer(season_number, exception: false)
        id = number && Catalog::PublishedCardSeasonId.call(slug:, season_number: number)
        id ? Success(id) : Failure(:unknown_card)
      end

      def locked_play(player, puzzle)
        Success(PixelPlay.create_or_find_by!(player_id: player.id, puzzle_id: puzzle.id).tap(&:lock!))
      end

      def playing(play) = play.finished? ? Failure(:finished) : Success()

      def card_ids(card_season_ids)
        Catalog::CardSeasonFacts.call.where(id: card_season_ids).pluck(:id, :card_id).to_h
      end

      def untried(play, cards, answer_id)
        play.card_season_ids.any? { cards[it] == cards[answer_id] } ? Failure(:repeat) : Success()
      end

      def record(play, puzzle, cards, answer_id, now)
        attempts = play.card_season_ids + [ answer_id ]
        found = cards[answer_id] == cards[puzzle.card_season_id]
        ended = found || attempts.size >= PixelPlay::ATTEMPTS
        capsule = step(grant_capsule(play, puzzle, now)) if found
        play.update!(card_season_ids: attempts, found_at: (now if found), finished_at: (now if ended),
          capsule_pack_id: capsule&.pack&.id, capsule_odds: capsule&.odds)
        step publish(DailyPixelAnswered.new(data: { player_id: play.player_id, puzzle_id: puzzle.id, attempts: attempts.size, found:,
          pack_token: capsule&.pack&.token, odds: capsule&.odds&.transform_keys(&:to_s) }), stream_name: stream_name(play.player_id))
        play
      end

      Capsule = Data.define(:pack, :odds)

      def grant_capsule(play, puzzle, now)
        pool = DrawPool.current
        return Failure(:no_season) if pool.nil?

        odds = PixelOdds.at(Clock.gauge(now, puzzle.puzzle_date, play.card_season_ids.size))
        pack = Pack.create!(Pack.row(player_id: play.player_id, kind: :pixel, season_id: pool.season_id, available_at: now,
          card_season_ids: Game::Draw.pack(odds:, size: Pack::PIXEL_SIZE, random: @random, pool:)))
        Success(Capsule.new(pack:, odds:))
      end
    end
  end
end
