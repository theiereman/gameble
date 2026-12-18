module Game
  module Squads
    class RemovePlayerFromSquad < Operation
      include SquadSteps

      def call(player:)
        player = step require_account(player)

        transaction do
          TradeLocks.players(player.id, *Departure.partner_ids(player))
          squad = squad_of(player)
          if squad
            SquadMember.where(squad_id: squad.id, player_id: player.id).delete_all
            remaining = member_ids(squad)
            succeed_or_dissolve(squad, player, remaining)
            step Departure::Silent.new.call(player:)
            step publish(SquadLeft.new(data: { squad_token: squad.token, player_ids: [ player.id, *remaining ], dissolved: remaining.empty? }),
              stream_name: stream_name(player.id))
          end
          player
        end
      end

      class Silent < RemovePlayerFromSquad
        include Game::Silent
      end

      private

      def succeed_or_dissolve(squad, player, remaining)
        if remaining.empty?
          dissolve(squad)
        elsif squad.leader_id == player.id
          squad.update!(leader_id: SquadMember.where(squad_id: squad.id).order(:joined_at, :player_id).pick(:player_id))
        end
      end
    end
  end
end
