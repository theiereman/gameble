module Game
  module Missions
    class Complete < Operation
      def call(player:, mission:, period_start:, completed_at:)
        player = step require_player(player)
        period = step running(mission, period_start)
        mission = period.mission(mission)
        return false if MissionCompletion.of_period(player.id, period_start).exists?(mission: mission.key)

        transaction do
          step lock_bank(player)
          next false unless Progress.reached?(player, mission, period)

          recorded = MissionCompletion.record(player_id: player.id, mission: mission.key, period_start:, completed_at:)
          step announce(player, mission, period_start) if recorded
          recorded
        end
      end

      private

      def running(key, period_start)
        period = Periods.holding(key, among: Periods.starting(period_start))
        period ? Success(period) : Failure(:mission_not_running)
      end

      def announce(player, mission, period_start)
        publish(MissionCompleted.new(data: { player_id: player.id, mission: mission.key, period_start: period_start.iso8601 }),
          stream_name: stream_name(player.id))
      end
    end
  end
end
