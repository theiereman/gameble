module Game
  module DailyPixel
    module ParisTime
      def self.call(time) = time.in_time_zone(Clock::ZONE)
    end
  end
end
