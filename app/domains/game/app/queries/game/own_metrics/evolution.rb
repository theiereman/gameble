module Game
  module OwnMetrics
    module Evolution
      WEEKS = 12

      Mark = Data.define(:kind, :week_start, :service, :grade)

      Chart = Data.define(:weeks, :series, :marks) do
        def points? = series.values.flatten.any?
      end

      def self.for(player, now:)
        weeks = ServiceSnapshot.where(week_start: ..WeeklyGoal.week_start(now)).distinct.order(week_start: :desc).limit(WEEKS).pluck(:week_start).sort
        percentiles = ServiceSnapshot.where(player_id: player.id, week_start: weeks).pluck(:service, :week_start, :percentile)
          .to_h { |service, week, percentile| [ [ service, week ], percentile ] }
        Chart.new(weeks, Services::KEYS.index_with { |service| weeks.map { percentiles[[ service, it ]] } }, marks(player, weeks))
      end

      def self.marks(player, weeks)
        return [] if weeks.empty?

        promotions = promotion_times(player).map { |(service, grade), time| Mark.new(:promotion, WeeklyGoal.week_start(time), service, grade) }
        feats = AchievementUnlock.where(player_id: player.id, achievement: Services::FEATS.values).pluck(:achievement, :unlocked_at)
          .map { |achievement, time| Mark.new(:feat, WeeklyGoal.week_start(time), Services::FEATS.key(achievement), nil) }
        (promotions + feats).select { weeks.include?(it.week_start) }.sort_by { [ it.week_start, it.kind == :feat ? 1 : 0, Services::KEYS.index(it.service), it.grade.to_i ] }
      end

      def self.promotion_times(player)
        noticed = PromotionNotice.where(player_id: player.id).pluck(:service, :grade, :created_at)
        announced = FeedEntry.where(player_id: player.id, kind: "promotion").pluck(:service, :grade, :occurred_at)
        (noticed + announced).group_by { |service, grade, _| [ service, grade ] }.transform_values { |rows| rows.map(&:last).min }
      end
      private_class_method :marks, :promotion_times
    end
  end
end
