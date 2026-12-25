module Game
  module Handlers
    module Missions
      EVENTS = Game::Missions::Sources::EVENTS

      def self.call(event)
        Game::Missions::Sources.following(event).each do |action, source|
          source.moments(event).each { |player_id, at| Game::Missions::ScheduleCompletions.call(player_id, action, at) }
        end
      end
    end
  end
end
