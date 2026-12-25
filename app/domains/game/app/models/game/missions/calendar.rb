module Game
  module Missions
    module Calendar
      DAILY_LISTS = { Date.new(2020, 1, 1) => %w[capsules trade duel entrust sale daily_pixel practice_duel] }.freeze

      def self.daily(date, lists: DAILY_LISTS)
        starts_on = started(date, lists)
        starts_on ? DailyLaps.new(lists.fetch(starts_on)).day((date - starts_on).to_i).map { Catalogue.fetch(it) } : []
      end

      def self.daily_list(date, lists: DAILY_LISTS) = lists.fetch(started(date, lists), []).map { Catalogue.fetch(it) }

      def self.started(date, lists) = lists.keys.select { it <= date }.max
      private_class_method :started
    end
  end
end
