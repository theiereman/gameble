module Game
  module Squads
    # The leader's friends an invitation can reach: in no squad, their profile open to friends. One invited and still standing,
    # ignored included, stays listed as invited until the invitation lapses.
    module InvitableFriends
      STANDING_INVITATIONS = %w[pending ignored].freeze

      Row = Data.define(:presence, :invited) do
        def player = presence.player

        def invited? = invited
      end

      def self.for(squad, leader, now: Time.current)
        friend_ids = Connections.ids_for(leader, kinds: %i[friend])
        return [] if friend_ids.empty?

        seated = SquadMember.where(player_id: friend_ids).pluck(:player_id)
        invited = SquadInvitation.where(squad_id: squad.id, invitee_id: friend_ids, status: STANDING_INVITATIONS, expires_at: now..).pluck(:invitee_id)
        FriendsPresence.call(leader, now:).filter_map do |presence|
          id = presence.player.id
          Row.new(presence:, invited: invited.include?(id)) if friend_ids.include?(id) && !seated.include?(id) && presence.state != :private
        end
      end
    end
  end
end
