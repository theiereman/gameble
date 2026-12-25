module Game
  module Missions
    module Period
      DAYS_KEPT = 14

      def starts_at = date.in_time_zone("UTC")

      def ends_at = (date + length).in_time_zone("UTC")

      def window = starts_at...ends_at

      def waiting?(now) = ends_at <= now && now < ends_at + DAYS_KEPT.days

      def previous = with(date: date - length)

      def mission(key) = missions.find { it.key == key }
    end
  end
end
