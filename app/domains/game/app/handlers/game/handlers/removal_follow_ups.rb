module Game
  module Handlers
    # A removal's handlers end duels and pay their pot without publishing: what the inner events would have set going
    # is set going here, from the rows those handlers left.
    module RemovalFollowUps
      EVENTS = RemovalAftermath::EVENTS

      def self.call(event)
        aftermath = RemovalAftermath.call(event)
        return if aftermath.empty?

        Achievements.removed(aftermath)
        CardBacks.removed(aftermath)
        GoalsReached.removed(aftermath)
        SetTierFeed.removed(aftermath)
        Metrics.removed(aftermath)
        SeasonRatings.removed(aftermath)
      end
    end
  end
end
