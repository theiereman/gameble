module Game
  module Missions
    module CapsuleGranting
      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      private

      def published_pool
        pool = DrawPool.current
        pool ? Success(pool) : Failure(:mission_no_season)
      end

      def grant(completion, period, pool:, now:)
        pack = Pack.create!(Capsules.row(completion.player_id, period.capsule_kind, pool:, now:, random: @random))
        completion.update!(pack_id: pack.id)
        pack
      end

      def announce_collected(player, packs)
        publish(MissionCapsulesCollected.new(data: { player_id: player.id, pack_ids: packs.map(&:id) }), stream_name: stream_name(player.id))
      end
    end
  end
end
