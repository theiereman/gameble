module Game
  module Handlers
    module SetTierFeed
      EVENTS = [ Game::SetCompleted ].freeze

      def self.call(event)
        FeedEntry.record_completion(player_id: event.data.fetch(:player_id), set_id: event.data.fetch(:set_id),
          now: event.metadata[:timestamp] || Time.current)
      end

      def self.removed(aftermath)
        aftermath.completed_tiers.each { FeedEntry.record_completion(player_id: it.player_id, set_id: it.set_id, now: it.reached_at) }
      end
    end
  end
end
