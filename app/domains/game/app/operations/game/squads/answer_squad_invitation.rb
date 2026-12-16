module Game
  module Squads
    class AnswerSquadInvitation < Operation
      include SquadSteps

      ANSWERS = %w[accept ignore].freeze

      def call(player:, invitation_token:, answer:)
        player = step require_player(player)
        step valid_answer(answer)
        squad_id = step squad_of_invitation(player, invitation_token)

        transaction do
          player = step lock_open_player(player) if answer == "accept"
          squad = Squad.lock.find(squad_id)
          invitation = step pending_invitation(player, invitation_token)
          answer == "accept" ? step(accept(invitation, squad, player)) : ignore(invitation)
          step publish(SquadInvitationAnswered.new(data: { squad_token: squad.token, invitation_token: invitation.token, accepted: answer == "accept",
            player_ids: answer == "accept" ? member_ids(squad) : [ invitation.inviter_id, player.id ] }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def valid_answer(answer) = ANSWERS.include?(answer.to_s) ? Success() : Failure(:invalid_answer)

      def squad_of_invitation(player, token)
        squad_id = token.is_a?(String) ? SquadInvitation.where(token:, invitee_id: player.id).pick(:squad_id) : nil
        squad_id ? Success(squad_id) : Failure(:invitation_not_found)
      end

      def pending_invitation(player, token)
        invitation = SquadInvitation.lock.find_by(token:, invitee_id: player.id)
        return Failure(:invitation_not_found) if invitation.nil?
        return Failure(:invitation_closed) unless invitation.status == "pending"

        invitation.expires_at > Time.current ? Success(invitation) : Failure(:invitation_closed)
      end

      def accept(invitation, squad, player)
        state = lock_state(player)
        return Failure(:squad_dissolved) if squad.dissolved?
        return Failure(:already_in_squad) if SquadMember.exists?(player_id: player.id)
        return Failure(:squad_full) if squad.full?

        cooldown = cooled_down(state)
        return cooldown if cooldown.failure?

        invitation.update!(status: "accepted")
        seat(squad, player)
        mark_changed(state)
        Success()
      end

      def ignore(invitation) = invitation.update!(status: "ignored")
    end
  end
end
