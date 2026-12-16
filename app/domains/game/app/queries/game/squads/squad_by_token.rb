module Game
  module Squads
    module SquadByToken
      def self.call(token)
        return nil unless token.is_a?(String) && token.present?

        Squad.live.find_by(token:)
      end
    end
  end
end
