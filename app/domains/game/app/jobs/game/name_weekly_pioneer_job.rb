module Game
  class NameWeeklyPioneerJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current)
      first = PioneerBoard.ranked(:last_week, now:).first
      NameWeeklyPioneer.new.call(player: Accounts::PlayerById.call(first.player_id), week_start: WeeklyGoal.week_start(now) - 7) if first
    end
  end
end
