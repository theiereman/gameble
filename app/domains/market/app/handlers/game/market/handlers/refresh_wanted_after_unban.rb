module Game
  module Market
    module Handlers
      module RefreshWantedAfterUnban
        def self.call(event)
          RefreshWantedJob.perform_later(event.data.fetch(:player_id))
        end
      end
    end
  end
end
