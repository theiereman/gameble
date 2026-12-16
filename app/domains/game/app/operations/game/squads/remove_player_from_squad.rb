module Game
  module Squads
    class RemovePlayerFromSquad < Operation
      include SquadSteps

      def call(player:)
        player = step require_account(player)

        transaction do
          TradeLocks.players(player.id, *Departure.partner_ids(player))
          squad_id = SquadMember.where(player_id: player.id).pick(:squad_id)
          squad = squad_id && Squad.lock.find_by(id: squad_id)
          if squad
            SquadMember.where(squad_id: squad.id, player_id: player.id).delete_all
            succeed_or_dissolve(squad, player)
            step Departure::Silent.new.call(player:)
          end
          player
        end
      end

      private

      def succeed_or_dissolve(squad, player)
        heir = SquadMember.where(squad_id: squad.id).order(:joined_at, :player_id).pick(:player_id)
        if heir.nil?
          squad.update!(dissolved_at: Time.current)
        elsif squad.leader_id == player.id
          squad.update!(leader_id: heir)
        end
      end
    end
  end
end
