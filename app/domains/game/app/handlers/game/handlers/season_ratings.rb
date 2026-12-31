module Game
  module Handlers
    module SeasonRatings
      def self.call(event) = RateSeasonDuelJob.perform_later(event.data.fetch(:duel_id))

      def self.removed(aftermath) = aftermath.finished.each { RateSeasonDuelJob.perform_later(it.duel_id) }
    end
  end
end
