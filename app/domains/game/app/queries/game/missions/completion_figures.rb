module Game
  module Missions
    module CompletionFigures
      FIRST_DAY = Date.new(2026, 12, 25)
      FIRST_WEEK = Date.new(2026, 12, 21)
      DAYS = 30
      WEEKS = 8

      Figures = Data.define(:days, :weeks)
      PeriodRow = Data.define(:date, :active, :missions)
      MissionRow = Data.define(:key, :target, :finished, :share)

      def self.call(now: Time.current, first_day: FIRST_DAY, first_week: FIRST_WEEK)
        Figures.new(days: rows(Day.at(now), DAYS, first_day, now), weeks: rows(Week.at(now), WEEKS, first_week, now))
      end

      def self.rows(current, most, first, now)
        Enumerator.produce(current, &:previous).take(most).take_while { it.date >= first }.map { row(it, now) }
      end

      def self.row(period, now)
        members = ActiveMembers.as_of([ period.ends_at - 1.second, now ].min)
        active = members.count
        finished = MissionCompletion.where(period_start: period.date, player_id: members).group(:mission).count
        PeriodRow.new(date: period.date, active:, missions: period.missions.map { mission_row(it, finished.fetch(it.key, 0), active) })
      end

      def self.mission_row(mission, finished, active)
        MissionRow.new(key: mission.key, target: mission.target, finished:, share: (finished * 100.0 / active if active.positive?))
      end

      private_class_method :rows, :row, :mission_row
    end
  end
end
