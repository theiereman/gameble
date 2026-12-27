module Game
  module Missions
    module Panel
      Line = Data.define(:key, :target, :count, :collected) do
        def collected? = collected
        def finished? = count >= target
      end

      Section = Data.define(:period, :daily_capsule, :lines) do
        def done? = [ nil, :collected ].include?(daily_capsule) && lines.all?(&:collected?)
        def ends_at = period.ends_at
      end

      Sections = Data.define(:waiting, :day, :week)

      def self.call(player, bank:, now: Time.current)
        day, week = Periods.at(now)
        stored = MissionCompletion.of_period(player.id, [ day.date, week.date ]).or(MissionCompletion.uncollected_since(player.id, Periods.oldest_waiting(now))).to_a
        completions = stored.index_by { [ it.period_start, it.mission ] }
        Sections.new(waiting: stored.count { it.waiting?(now) },
          day: Section.new(period: day, daily_capsule: daily_capsule(bank), lines: lines(player, day, completions)),
          week: Section.new(period: week, daily_capsule: nil, lines: lines(player, week, completions)))
      end

      def self.lines(player, period, completions)
        period.missions.map { line(player, it, period, completions[[ period.date, it.key ]]) }
      end

      def self.line(player, mission, period, completion)
        Line.new(key: mission.key, target: mission.target, collected: completion&.collected? || false,
          count: completion ? mission.target : Progress.call(player, mission, period))
      end

      def self.daily_capsule(bank)
        return :collected if bank[:bonus_collected]

        bank[:bonus_collectable] ? :to_collect : :unavailable
      end

      private_class_method :lines, :line, :daily_capsule
    end
  end
end
