module Game
  class BackfillWeeklyPioneers < ApplicationOperation
    def call(now: Time.current)
      unnamed = (discovery_weeks(WeeklyGoal.week_start(now)) - WeeklyPioneer.pluck(:week_start)).sort
      unnamed.count { NameFirstPioneer.new.call(week_start: it).success? }
    end

    private

    def discovery_weeks(current_week)
      FirstDiscovery.where(discovered_at: ...current_week.in_time_zone("UTC")).distinct.pluck(Arel.sql("date_trunc('week', discovered_at)::date"))
    end
  end
end
