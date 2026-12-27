module Game
  module Missions
    module Rules
      def self.daily(now = Time.current) = published(Calendar.daily_list(Day.at(now).date))

      def self.weekly = published(Calendar.weekly_list)

      def self.days_kept = Period::DAYS_KEPT

      def self.published(missions) = missions.map { [ it.key, it.target ] }
      private_class_method :published
    end
  end
end
