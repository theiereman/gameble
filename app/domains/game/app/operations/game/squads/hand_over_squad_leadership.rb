module Game
  module Squads
    class HandOverSquadLeadership < Operation
      include SquadSteps

      def call(player:, successor_token:)
        player = step require_player(player)

        transaction do
          squad = step led_squad(player)
          successor = step member_by_token(squad, successor_token, except: player)
          squad.update!(leader_id: successor.id)
          step publish(SquadLeadershipHandedOver.new(data: { squad_token: squad.token, player_ids: [ player.id, successor.id ] }),
            stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def led_squad(player)
        squad_id = SquadMember.where(player_id: player.id).pick(:squad_id)
        squad = squad_id && Squad.lock.find_by(id: squad_id)
        squad&.leader_id == player.id ? Success(squad) : Failure(squad ? :not_leader : :not_in_squad)
      end

      def member_by_token(squad, token, except:)
        candidate = token.is_a?(String) ? Accounts::PlayerDirectory.call.find_by(token:) : nil
        member = candidate && candidate.id != except.id && SquadMember.exists?(squad_id: squad.id, player_id: candidate.id)
        member && !candidate.removed? ? Success(candidate) : Failure(:not_a_member)
      end
    end
  end
end
