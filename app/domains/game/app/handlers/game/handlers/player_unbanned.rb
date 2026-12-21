module Game
  module Handlers
    module PlayerUnbanned
      def self.call(event)
        player = Accounts::PlayerById.call(event.data.fetch(:player_id))
        Conversations::ShowMessagesOfUnbannedPlayer.new.call(player:).value!
      end
    end
  end
end
