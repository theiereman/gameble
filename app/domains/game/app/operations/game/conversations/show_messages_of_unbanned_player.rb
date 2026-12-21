module Game
  module Conversations
    # An unban gives back the messages the ban hid; the ones staff hid stay hidden.
    class ShowMessagesOfUnbannedPlayer < Operation
      def call(player:)
        player = step require_account(player)

        Message.where(author_id: player.id, hidden_by: "ban").update_all(hidden_at: nil, hidden_by: nil)
        player
      end
    end
  end
end
