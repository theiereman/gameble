module Game
  module Missions
    module Finished
      def self.rows(player, periods, at:)
        periods.flat_map do |period|
          reached = period.missions.select { Progress.reached?(player, it, period) }
          reached.map { { player_id: player.id, mission: it.key, period_start: period.date, completed_at: at } }
        end
      end
    end
  end
end
