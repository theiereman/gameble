module Game
  module Squads
    class RemoveFromSquad < Operation
      include SquadSteps

      def call(player:, member_token:)
        player = step require_player(player)
        member = step find_member(player, member_token)

        transaction do
          TradeLocks.players(player.id, member.id, *Departure.partner_ids(member))
          squad = step led_squad(player)
          step member_of(squad, member)
          SquadMember.where(squad_id: squad.id, player_id: member.id).delete_all
          SquadExclusion.upsert({ squad_id: squad.id, player_id: member.id, created_at: Time.current }, unique_by: %i[squad_id player_id])
          SquadNotice.write(member.id, "removed", squad.token)
          step Departure.new.call(player: member)
          step publish(SquadMemberRemoved.new(data: { squad_token: squad.token, player_ids: [ member.id, *member_ids(squad) ] }),
            stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def find_member(player, token)
        member = token.is_a?(String) ? Accounts::PlayerDirectory.call.find_by(token:) : nil
        member && member.id != player.id ? Success(member) : Failure(:not_a_member)
      end

      def member_of(squad, member) = SquadMember.exists?(squad_id: squad.id, player_id: member.id) ? Success() : Failure(:not_a_member)
    end
  end
end
