module Game
  module Handlers
    module VisibilityChanged
      def self.call(event)
        return unless event.data.fetch(:visibility) == "private"

        player = Accounts::PlayerById.call(event.data.fetch(:player_id))
        TradeLocks.players(*LoseByRemoval.counterpart_ids(player))
        EndChallengesOf::Silent.new.call(player:).value!
        CancelOpenTrades::Silent.new.call(player:).value!
        Squads::RemovePlayerFromSquad::Silent.new.call(player:).value!
      end
    end
  end
end
