module Game
  module Missions
    module Progress
      def self.call(player, mission, period) = mission.count(player.id, period.window)

      def self.reached?(player, mission, period) = call(player, mission, period) >= mission.target
    end
  end
end
