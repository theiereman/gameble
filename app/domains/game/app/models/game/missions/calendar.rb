module Game
  module Missions
    module Calendar
      DAILY_LISTS = { Date.new(2020, 1, 1) => %w[capsules daily_pixel practice_duel] }.freeze

      def self.daily(date)
        starts_on = DAILY_LISTS.keys.select { it <= date }.max
        starts_on ? DAILY_LISTS.fetch(starts_on).map { Catalogue.fetch(it) } : []
      end
    end
  end
end
