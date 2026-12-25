module Game
  module Missions
    module ScheduleCompletions
      def self.call(player_id, action, at)
        moved = Day.at(at).missions.select { it.action == action }
        CompleteJob.perform_later(player_id, moved.map(&:key), at) if moved.any?
      end
    end
  end
end
