module Game
  module Squads
    class InviteToSquad < Operation
      include SquadSteps

      def call(player:, invitee_token:)
        player = step require_player(player)
        invitee = step find_invitee(invitee_token)

        transaction do
          invitee = step lock_friend(player, invitee)
          squad = step led_squad(player)
          expire_stale(squad)
          step open_invitation(squad, invitee)
          SquadExclusion.where(squad_id: squad.id, player_id: invitee.id).delete_all
          invitation = SquadInvitation.create!(squad:, inviter_id: player.id, invitee_id: invitee.id, expires_at: INVITATION_LIFETIME.from_now)
          SquadNotice.write(invitee.id, "invitation", invitation.token)
          step publish(SquadInvitationSent.new(data: { squad_token: squad.token, invitation_token: invitation.token, player_ids: [ player.id, invitee.id ] }),
            stream_name: stream_name(player.id))
          invitation
        end
      end

      private

      def find_invitee(token)
        invitee = player_by_token(token)
        invitee ? Success(invitee) : Failure(:not_a_friend)
      end

      def lock_friend(player, invitee)
        locked = Accounts::PlayerDirectory.call.lock("FOR SHARE").find_by(id: invitee.id)
        return Failure(:not_a_friend) if locked.nil? || locked.removed? || !FriendshipBetween.call(player, locked)

        Success(locked)
      end

      def expire_stale(squad)
        SquadInvitation.pending.where(squad_id: squad.id, expires_at: ...Time.current).update_all(status: "expired", updated_at: Time.current)
      end

      def open_invitation(squad, invitee)
        return Failure(:invitee_in_squad) if SquadMember.exists?(player_id: invitee.id)
        return Failure(:profile_private) unless ProfileAccess.open_to_friends?(invitee)
        return Failure(:squad_full) if squad.full?

        pending = SquadInvitation.pending.where(squad_id: squad.id)
        return Failure(:too_many_invitations) if pending.count >= MAX_PENDING_INVITATIONS

        standing = SquadInvitation.where(squad_id: squad.id, invitee_id: invitee.id, status: InvitableFriends::STANDING_INVITATIONS, expires_at: Time.current..)
        standing.exists? ? Failure(:already_invited) : Success()
      end
    end
  end
end
