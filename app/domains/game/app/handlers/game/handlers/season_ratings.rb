module Game
  module Handlers
    module SeasonRatings
      def self.call(event) = RateSeasonDuelJob.perform_later(event.data.fetch(:duel_id))
    end
  end
end
