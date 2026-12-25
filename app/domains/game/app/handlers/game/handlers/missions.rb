module Game
  module Handlers
    module Missions
      EVENTS = Game::Missions::Catalogue::EVENTS

      def self.call(event)
        counted(event).group_by(&:first).each do |(player_id, at), missions|
          Game::Missions::CompleteJob.perform_later(player_id, missions.map(&:last), at)
        end
      end

      def self.counted(event)
        following = Game::Missions::Catalogue::ALL.values.select { it.follows?(event) }
        following.flat_map do |mission|
          mission.moments(event).filter_map do |player_id, at|
            [ [ player_id, at ], mission.key ] if Game::Missions::Day.at(at).mission(mission.key)
          end
        end
      end
      private_class_method :counted
    end
  end
end
