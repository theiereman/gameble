module Game
  module Missions
    Day = Data.define(:date) do
      def self.at(time) = new(date: time.utc.to_date)

      def starts_at = date.in_time_zone("UTC")

      def ends_at = date.next_day.in_time_zone("UTC")

      def window = starts_at...ends_at

      def missions = Calendar.daily(date)

      def mission(key) = missions.find { it.key == key }
    end
  end
end
