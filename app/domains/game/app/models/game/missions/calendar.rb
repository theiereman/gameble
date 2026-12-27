module Game
  module Missions
    module Calendar
      DAILY_LISTS = { Date.new(2020, 1, 1) => %w[capsules trade duel entrust sale daily_pixel practice_duel] }.freeze
      EVERY_WEEK = "weekly_capsules"
      WEEKS_IN_TURN = %w[weekly_friends weekly_duels].freeze
      FIRST_FRIENDS_WEEK = Date.new(2026, 12, 21)

      def self.daily(date, lists: DAILY_LISTS)
        starts_on = started(date, lists)
        starts_on ? DailyLaps.new(lists.fetch(starts_on)).day((date - starts_on).to_i).map { Catalogue.fetch(it) } : []
      end

      def self.daily_list(date, lists: DAILY_LISTS) = lists.fetch(started(date, lists), []).map { Catalogue.fetch(it) }

      def self.weekly(date) = date.monday? ? [ EVERY_WEEK, in_turn(date) ].map { Catalogue.fetch(it) } : []

      def self.weekly_list = [ EVERY_WEEK, *WEEKS_IN_TURN ].map { Catalogue.fetch(it) }

      def self.started(date, lists) = lists.keys.select { it <= date }.max

      def self.in_turn(monday) = WEEKS_IN_TURN[(monday - FIRST_FRIENDS_WEEK).to_i / 7 % WEEKS_IN_TURN.size]
      private_class_method :started, :in_turn
    end
  end
end
