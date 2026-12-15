module Game
  module DailyPixel
    # An instant on the wall clock the puzzle follows.
    module ParisTime
      def self.call(time) = time.in_time_zone(Clock::ZONE)
    end
  end
end
