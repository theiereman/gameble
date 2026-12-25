module Game
  module Missions
    Week = Data.define(:date) do
      include Period

      def self.at(time) = new(date: time.utc.to_date.beginning_of_week(:monday))

      def length = 7

      def missions = Calendar.weekly(date)

      def capsule_kind = :weekly_mission
    end
  end
end
