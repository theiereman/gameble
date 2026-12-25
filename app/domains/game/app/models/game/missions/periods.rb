module Game
  module Missions
    module Periods
      KINDS = [ Day, Week ].freeze

      def self.at(time) = KINDS.map { it.at(time) }

      def self.starting(date) = KINDS.map { it.new(date:) }

      def self.holding(key, among:) = among.find { it.mission(key) }
    end
  end
end
