module Game
  class NameWeeklyPioneerJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current)
      NameFirstPioneer.new.call(week_start: WeeklyGoal.week_start(now) - 7)
    end
  end
end
