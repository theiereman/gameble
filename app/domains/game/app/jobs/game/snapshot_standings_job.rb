module Game
  class SnapshotStandingsJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current)
      SnapshotServiceStandings.new.call(week_start: WeeklyGoal.week_start(now)).value!
    end
  end
end
