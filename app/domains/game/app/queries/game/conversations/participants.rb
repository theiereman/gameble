module Game
  module Conversations
    # The players of a conversation, read from its kind; a later kind adds one branch here.
    module Participants
      def self.for(conversation)
        ids = case conversation.kind
        when "trade" then Trade.where(id: conversation.trade_id).pick(:proposer_id, :recipient_id)
        end
        Accounts::PlayerDirectory.call.where(id: ids || []).order(:id).to_a
      end
    end
  end
end
