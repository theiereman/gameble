module Game
  module Missions
    module Panel
      Line = Data.define(:key, :target, :count, :collected) do
        def collected? = collected
        def finished? = count >= target
      end

      Section = Data.define(:day, :daily_capsule, :lines) do
        def done? = daily_capsule == :collected && lines.all?(&:collected?)
        def ends_at = day.ends_at
      end

      def self.call(player, bank:, now: Time.current)
        day = Day.at(now)
        completions = MissionCompletion.of_period(player.id, day.date).index_by(&:mission)
        Section.new(day:, daily_capsule: daily_capsule(bank), lines: day.missions.map { line(player, it, day, completions[it.key]) })
      end

      def self.line(player, mission, day, completion)
        Line.new(key: mission.key, target: mission.target, collected: completion&.collected? || false,
          count: completion ? mission.target : Progress.call(player, mission, day))
      end

      def self.daily_capsule(bank)
        return :collected if bank[:bonus_collected]

        bank[:bonus_collectable] ? :to_collect : :unavailable
      end

      private_class_method :line, :daily_capsule
    end
  end
end
