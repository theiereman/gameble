module Game
  module OwnMetrics
    module Conditions
      RISE_WEEKS = 4

      Figure = Data.define(:service, :figure, :current_threshold, :next_threshold, :rise) do
        def met? = figure >= next_threshold

        def missing = [ next_threshold - figure, 0 ].max

        def value = figure

        def target = next_threshold

        def unit = service
      end

      Days = Data.define(:days, :current_floor, :floor) do
        def met? = days >= floor

        def missing = [ floor - days, 0 ].max

        def value = days

        def target = floor

        def unit = "days"
      end

      Feat = Data.define(:achievement, :earned_on) do
        def met? = !earned_on.nil?

        def missing = met? ? 0 : 1

        def value = missing.zero? ? 1 : 0

        def target = 1

        def unit = "feat"
      end

      def self.for(player, focus, next_grade, now:)
        conditions = [ figure(focus, next_grade, now), days(player, next_grade) ]
        conditions << feat(player, focus.service) if next_grade == Services::GRADES.last.grade
        conditions
      end

      def self.figure(focus, next_grade, now)
        thresholds = ServiceThreshold.where(service: focus.service, grade: [ next_grade - 1, next_grade ]).pluck(:grade, :value).to_h
        Figure.new(focus.service, focus.figure, thresholds[next_grade - 1], thresholds.fetch(next_grade), rise(focus.service, next_grade, now))
      end

      def self.days(player, next_grade)
        floors = Services::GRADES.to_h { [ it.grade, it.days_of_service ] }
        Days.new(DailyBonusClaim.where(player_id: player.id).count, floors[next_grade - 1], floors.fetch(next_grade))
      end

      def self.feat(player, service)
        achievement = Services::FEATS.fetch(service)
        Feat.new(achievement, AchievementUnlock.where(player_id: player.id, achievement:).pick(:unlocked_at)&.utc&.to_date)
      end

      def self.rise(service, grade, now)
        latest = ServiceThresholdSnapshot.where(week_start: ..WeeklyGoal.week_start(now)).maximum(:week_start)
        return unless latest

        earlier = latest - 7 * RISE_WEEKS
        values = ServiceThresholdSnapshot.where(service:, grade:, week_start: [ latest, earlier ]).pluck(:week_start, :value).to_h
        values.fetch(latest) - values.fetch(earlier) if values.size == 2
      end
      private_class_method :figure, :days, :feat, :rise
    end
  end
end
