module Game
  module Missions
    class CollectCapsule < Operation
      include CapsuleGranting

      def call(player:, mission:, period_start:)
        player = step require_player(player)

        transaction do
          step lock_bank(player)
          now = Time.current
          period = step running(mission, period_start, now)
          mission = period.mission(mission)
          completion = step uncollected(player, mission, period)
          pool = step published_pool
          completion ||= recorded(player, mission, period, now)
          pack = grant(completion, period, pool:, now:)
          step announce_collected(player, [ pack ])
          pack
        end
      end

      private

      def running(key, period_start, now)
        period = Periods.holding(key, among: Periods.at(now).select { it.date == period_start })
        period ? Success(period) : Failure(:mission_not_running)
      end

      def uncollected(player, mission, period)
        completion = completion_of(player, mission, period)
        return Failure(:mission_already_collected) if completion&.collected?

        completion || Progress.reached?(player, mission, period) ? Success(completion) : Failure(:mission_not_finished)
      end

      def recorded(player, mission, period, now)
        MissionCompletion.record(player_id: player.id, mission: mission.key, period_start: period.date, completed_at: now)
        completion_of(player, mission, period)
      end

      def completion_of(player, mission, period) = MissionCompletion.of_period(player.id, period.date).find_by(mission: mission.key)
    end
  end
end
