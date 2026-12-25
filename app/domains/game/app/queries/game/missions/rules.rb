module Game
  module Missions
    module Rules
      def self.daily(now = Time.current) = Calendar.daily_list(Day.at(now).date).map { [ it.key, it.target ] }
    end
  end
end
