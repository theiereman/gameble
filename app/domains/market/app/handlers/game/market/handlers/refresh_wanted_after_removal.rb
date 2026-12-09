module Game
  module Market
    module Handlers
      module RefreshWantedAfterRemoval
        EVENTS = Game::RemovalAftermath::EVENTS

        def self.call(event)
          aftermath = Game::RemovalAftermath.call(event)
          WantedRefresh.removed(aftermath) unless aftermath.empty?
        end
      end
    end
  end
end
