module Game
  module Handlers
    module PlayerBanned
      def self.call(event)
        player = Accounts::PlayerById.call(event.data.fetch(:player_id))
        TradeLocks.players(*LoseByRemoval.counterpart_ids(player))
        DropFriendsAndTrades.new.call(player:).value!
        LoseByRemoval.new.call(player:).value!
      end
    end
  end
end
