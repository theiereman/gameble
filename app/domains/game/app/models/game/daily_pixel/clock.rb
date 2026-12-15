module Game
  module DailyPixel
    module Clock
      ZONE = "Europe/Paris".freeze
      STEP_HOURS = [ 7, 9, 11, 13, 15, 17, 19, 21 ].freeze
      SLIDE_START = STEP_HOURS.first
      SLIDE_MINUTES = (STEP_HOURS.last - SLIDE_START) * 60
      FULL_GAUGE = 10_000
      MISS_COST = 2_500

      def self.step(now, date)
        1 + step_changes(date).count { it <= now }
      end

      def self.gauge(now, date, misses)
        zone = ActiveSupport::TimeZone[ZONE]
        local = now.in_time_zone(zone)
        elapsed = if local.to_date > date then SLIDE_MINUTES
        elsif local.to_date < date then 0
        else (local.hour * 60 + local.min - SLIDE_START * 60).clamp(0, SLIDE_MINUTES)
        end
        [ FULL_GAUGE - elapsed * FULL_GAUGE / SLIDE_MINUTES - MISS_COST * misses, 0 ].max
      end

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
