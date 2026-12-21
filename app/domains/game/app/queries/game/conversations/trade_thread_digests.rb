module Game
  module Conversations
    # What a list of trades shows of each thread: how many of the other player's messages the reader has not read, and the newest message they may see, as its text and whether the reader wrote it.
    module TradeThreadDigests
      Digest = Data.define(:unread, :last)
      Last = Data.define(:body, :own)
      NONE = Digest.new(unread: 0, last: nil)

      def self.call(player, trade_ids)
        return {} if player.nil? || trade_ids.empty?

        trades_by_conversation = Conversation.where(trade_id: trade_ids).pluck(:id, :trade_id).to_h
        return {} if trades_by_conversation.empty?

        unread = UnreadMessages.counts(player, trades_by_conversation.keys)
        newest = newest_lines(player, trades_by_conversation.keys)
        trades_by_conversation.to_h do |conversation_id, trade_id|
          [ trade_id, Digest.new(unread: unread.fetch(conversation_id, 0), last: newest[conversation_id]) ]
        end
      end

      def self.newest_lines(player, conversation_ids)
        ids = Message.where(conversation_id: conversation_ids).shown_to(player).group(:conversation_id).maximum(:id)
        Message.where(id: ids.values).pluck(:conversation_id, :body, :author_id).to_h do |conversation_id, body, author_id|
          [ conversation_id, Last.new(body:, own: author_id == player.id) ]
        end
      end
      private_class_method :newest_lines
    end
  end
end
