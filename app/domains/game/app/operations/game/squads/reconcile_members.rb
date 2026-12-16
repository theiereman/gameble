module Game
  module Squads
    class ReconcileMembers < Operation
      def self.evictable
        Accounts::PlayerDirectory.call.where(id: SquadMember.select(:player_id)).merge(
          Accounts::PlayerDirectory.call.removed.or(Accounts::PlayerDirectory.call.where(visibility: :private))
        )
      end

      def call(player:)
        player = step require_account(player)

        transaction do
          locked = Accounts::PlayerDirectory.call.lock("FOR SHARE").find_by(id: player.id)
          step RemovePlayerFromSquad.new.call(player:) if locked && !ProfileAccess.open_to_friends?(locked)
          player
        end
      end
    end
  end
end
