module Game
  module Missions
    class DailyLaps
      A_DAY = 3
      LAPS_A_BLOCK = A_DAY

      def initialize(keys)
        @keys = keys
      end

      def day(number)
        block, day = number.divmod(@keys.size)
        dealt(block).slice(day * A_DAY, A_DAY)
      end

      private

      def dealt(block)
        first_lap = block * LAPS_A_BLOCK
        (first_lap...first_lap + LAPS_A_BLOCK).reduce([]) do |dealt, lap|
          held_today = dealt.last(dealt.size % A_DAY)
          dealt + (shuffled(lap) - held_today) + held_today
        end
      end

      def shuffled(lap) = @keys.sort_by { Digest::SHA256.hexdigest("daily_mission:#{lap}:#{it}") }
    end
  end
end
