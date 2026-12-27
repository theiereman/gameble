module Game
  module Missions
    Day = Data.define(:date) do
      include Period

      def self.at(time) = new(date: time.utc.to_date)

      def length = 1

      def missions = Calendar.daily(date)

      def capsule_kind = :daily_mission
    end
  end
end
