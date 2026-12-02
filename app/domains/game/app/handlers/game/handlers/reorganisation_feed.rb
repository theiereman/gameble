module Game
  module Handlers
    module ReorganisationFeed
      def self.call(event)
        FeedEntry.record_reorganisation(now: event.metadata[:timestamp] || Time.current)
      end
    end
  end
end
