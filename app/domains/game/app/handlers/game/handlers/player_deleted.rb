module Game
  module Handlers
    module PlayerDeleted
      def self.call(event)
        player = Accounts::PlayerById.call(event.data.fetch(:player_id))
        holders = SharedGoalHolders.around([ player.id ]) - [ player.id ]
        ReleasePlayer.new.call(player:).value!
        holders.each { RecheckSharedGoalsJob.perform_later(it) }
      end
    end
  end
end
