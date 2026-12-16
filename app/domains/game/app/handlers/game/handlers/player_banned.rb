module Game
  module Handlers
    module PlayerBanned
      def self.call(event)
        player = Accounts::PlayerById.call(event.data.fetch(:player_id))
        TradeLocks.players(*LoseByRemoval.counterpart_ids(player))
        DropFriendsAndTrades::Silent.new.call(player:).value!
        LoseByRemoval::Silent.new.call(player:).value!
        Conversations::HideMessagesOfBannedPlayer.new.call(player:).value!
      end
    end
  end
end
