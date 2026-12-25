module Game
  module Missions
    class CollectWaiting < Operation
      include CapsuleGranting

      def call(player:)
        player = step require_player(player)

        transaction do
          step lock_bank(player)
          now = Time.current
          waiting = step waiting_for(player, now)
          pool = step published_pool
          packs = waiting.map { grant(it, it.period, pool:, now:) }
          step announce_collected(player, packs)
          packs
        end
      end

      private

      def waiting_for(player, now)
        waiting = MissionCompletion.waiting(player.id, now)
        waiting.any? ? Success(waiting) : Failure(:mission_none_waiting)
      end
    end
  end
end
