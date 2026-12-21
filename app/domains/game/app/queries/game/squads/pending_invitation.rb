module Game
  module Squads
    # The invitation to a squad its invitee can still answer.
    module PendingInvitation
      def self.for(squad, player, now: Time.current)
        return if squad.nil? || player.nil?

        SquadInvitation.waiting(now).find_by(squad_id: squad.id, invitee_id: player.id)
      end
    end
  end
end
