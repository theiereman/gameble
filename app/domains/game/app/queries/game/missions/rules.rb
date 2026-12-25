module Game
  module Missions
    module Rules
      def self.daily(now = Time.current) = Day.at(now).missions.map { [ it.key, it.target ] }
    end
  end
end
