module Game
  module Conversations
    # A ban takes the player's words out of the other player's thread; the author still sees them.
    class HideMessagesOfBannedPlayer < Operation
      def call(player:)
        player = step require_account(player)

        Message.where(author_id: player.id, hidden_at: nil).update_all(hidden_at: Time.current, hidden_by: "ban")
        player
      end
    end
  end
end
