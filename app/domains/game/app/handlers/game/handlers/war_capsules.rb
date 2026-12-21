module Game
  module Handlers
    # Each member of the winning roster still on it gets a war capsule, granted one player at a time after the commit.
    module WarCapsules
      EVENTS = [ Game::SquadWarSettled ].freeze

      def self.call(event)
        war = SquadWar.find_by!(token: event.data.fetch(:war_token))
        SquadWarMember.where(side_id: war.winner_side_id, left_at: nil).order(:id).pluck(:player_id).each do |player_id|
          Squads::GrantWarCapsuleJob.perform_later(war.token, player_id)
        end
      end
    end
  end
end
