module Game
  module Missions
    module Period
      def starts_at = date.in_time_zone("UTC")

      def ends_at = (date + length).in_time_zone("UTC")

      def window = starts_at...ends_at

      def previous = with(date: date - length)

      def mission(key) = missions.find { it.key == key }
    end
  end
end
