module Game
  module DailyPixel
    class CollectCapsule < Operation
      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      def call(player:, now: Time.current)
        player = step require_player(player)

        transaction do
          step lock_bank(player)
          play = step uncollected_play(player)
          pool = step published_pool
          pack = Pack.create!(Pack.row(player_id: player.id, kind: :pixel, season_id: pool.season_id, available_at: now,
            card_season_ids: Game::Draw.pack(odds: play.odds, size: Pack::PIXEL_SIZE, random: @random, pool:)))
          play.update!(capsule_pack_id: pack.id)
          step publish(DailyPixelCapsuleCollected.new(data: { player_id: player.id, pack_id: pack.id }), stream_name: stream_name(player.id))
          pack
        end
      end

      private

      def uncollected_play(player)
        play = PixelPlay.where(player_id: player.id, capsule_pack_id: nil).where.not(capsule_odds: nil).order(:finished_at, :id).lock.first
        play ? Success(play) : Failure(:nothing_to_collect)
      end

      def published_pool
        pool = DrawPool.current
        pool ? Success(pool) : Failure(:no_season)
      end
    end
  end
end
