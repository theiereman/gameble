module Game
  module Squads
    class LeaveSquad < Operation
      include SquadSteps

      def call(player:)
        player = step require_account(player)

        transaction do
          TradeLocks.players(player.id, *Departure.partner_ids(player))
          squad = step own_squad(player)
          state = lock_state(player)
          remaining = step remaining_members(squad, player)
          SquadMember.where(squad_id: squad.id, player_id: player.id).delete_all
          squad.update!(dissolved_at: Time.current) if remaining.empty?
          mark_changed(state)
          step Departure.new.call(player:)
          step publish(SquadLeft.new(data: { squad_token: squad.token, player_ids: [ player.id, *remaining ], dissolved: remaining.empty? }),
            stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def own_squad(player)
        squad_id = SquadMember.where(player_id: player.id).pick(:squad_id)
        squad = squad_id && Squad.lock.find_by(id: squad_id)
        squad && SquadMember.exists?(squad_id: squad.id, player_id: player.id) ? Success(squad) : Failure(:not_in_squad)
      end

      def remaining_members(squad, player)
        others = member_ids(squad) - [ player.id ]
        squad.leader_id == player.id && others.any? ? Failure(:leader_must_hand_over) : Success(others)
      end
    end
  end
end
