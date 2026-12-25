module Game
  module Missions
    class Complete < Operation
      def call(player:, mission:, period_start:, completed_at:)
        player = step require_player(player)
        day = Day.new(date: period_start)
        mission = step mission_of(day, mission)

        transaction do
          step lock_bank(player)
          next false unless Progress.reached?(player, mission, day)

          recorded = MissionCompletion.record(player_id: player.id, mission: mission.key, period_start:, completed_at:)
          step announce(player, mission, period_start) if recorded
          recorded
        end
      end

      private

      def mission_of(day, key)
        mission = day.mission(key)
        mission ? Success(mission) : Failure(:mission_not_running)
      end

      def announce(player, mission, period_start)
        publish(MissionCompleted.new(data: { player_id: player.id, mission: mission.key, period_start: period_start.iso8601 }),
          stream_name: stream_name(player.id))
      end
    end
  end
end
