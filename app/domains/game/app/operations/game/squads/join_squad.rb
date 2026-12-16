module Game
  module Squads
    class JoinSquad < Operation
      include SquadSteps

      def call(player:, squad_token:)
        player = step require_player(player)

        transaction do
          player = step lock_open_player(player)
          squad = step lock_squad(squad_token)
          state = lock_state(player)
          step open_seat(squad, player)
          step cooled_down(state)
          seat(squad, player)
          mark_changed(state)
          step publish(SquadJoined.new(data: { squad_token: squad.token, player_ids: member_ids(squad) }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def open_seat(squad, player)
        return Failure(:squad_dissolved) if squad.dissolved?
        return Failure(:squad_private) unless squad.public?
        return Failure(:removed_from_squad) if SquadExclusion.exists?(squad_id: squad.id, player_id: player.id)
        return Failure(:already_in_squad) if SquadMember.exists?(player_id: player.id)

        squad.full? ? Failure(:squad_full) : Success()
      end
    end
  end
end
