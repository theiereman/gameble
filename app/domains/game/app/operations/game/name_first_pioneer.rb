module Game
  class NameFirstPioneer < ApplicationOperation
    def call(week_start:)
      PioneerBoard.ranked(:last_week, now: (week_start + 7).in_time_zone("UTC")).each do |row|
        result = NameWeeklyPioneer.new.call(player: Accounts::PlayerById.call(row.player_id), week_start:)
        return step(result) unless result.failure == :player_required
      end
      step Failure(:player_required)
    end
  end
end
