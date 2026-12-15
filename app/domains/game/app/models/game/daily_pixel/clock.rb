module Game
  module DailyPixel
    # The sharpness step of a puzzle (1 to 9) from the Paris wall clock, and the instant it next changes.
    module Clock
      ZONE = "Europe/Paris".freeze
      STEP_HOURS = [ 7, 9, 11, 13, 15, 17, 19, 21 ].freeze

      def self.step(now, date)
        1 + step_changes(date).count { it <= now }
      end

      # The next step boundary, or the daily reset once the last step is shown.
      def self.next_change(now, date)
        step_changes(date).find { it > now } || reset_after(date)
      end

      def self.step_changes(date)
        zone = ActiveSupport::TimeZone[ZONE]
        STEP_HOURS.map { zone.local(date.year, date.month, date.day, it).utc }
      end
      private_class_method :step_changes

      def self.reset_after(date)
        (date + 1).in_time_zone("UTC").beginning_of_day
      end
      private_class_method :reset_after
    end
  end
end
