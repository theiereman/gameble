module Game
  module Market
    module Handlers
      module RebuildWantedAfterSeason
        def self.call(_event)
          RebuildAllWantedJob.perform_later
        end
      end
    end
  end
end
