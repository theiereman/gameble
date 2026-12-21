module Game
  module Conversations
    # What a player reads under a trade: the messages they may see, oldest first, and whether they can still write.
    module TradeThread
      WRITABLE_STATES = %i[yours theirs duel_received duel_sent].freeze
      private_constant :WRITABLE_STATES

      Line = Data.define(:token, :author, :body, :created_at, :own)
      View = Data.define(:trade_token, :lines, :count, :writable, :unread)

      def self.for(player, trade)
        conversation = Conversation.find_by(trade_id: trade.id)
        messages = conversation ? conversation.messages.shown_to(player).order(:id).to_a : []
        authors = Accounts::PlayerDirectory.call.where(id: messages.map(&:author_id).uniq).index_by(&:id)
        lines = messages.map { line(it, authors, player) }
        View.new(trade_token: trade.token, lines:, count: lines.size, writable: writable?(trade), unread: unread_count(conversation, messages, player))
      end

      def self.writable?(trade) = trade.state.in?(WRITABLE_STATES)

      def self.unread_count(conversation, messages, reader)
        return 0 unless conversation

        pointer = ConversationRead.where(conversation_id: conversation.id, player_id: reader.id).pick(:last_read_message_id).to_i
        messages.count { it.author_id != reader.id && it.id > pointer }
      end
      private_class_method :unread_count

      # One freshly posted message as the other player's screen draws it.
      def self.message(token, viewer)
        message = Message.shown_to(viewer).find_by(token:)
        return unless message

        conversation = message.conversation
        trade = Trade.find(conversation.trade_id)
        authors = Accounts::PlayerDirectory.call.where(id: message.author_id).index_by(&:id)
        count = conversation.messages.shown_to(viewer).count
        [ line(message, authors, viewer), trade.token, count ]
      end

      def self.line(message, authors, viewer)
        Line.new(token: message.token, author: authors.fetch(message.author_id), body: message.body, created_at: message.created_at,
          own: message.author_id == viewer.id)
      end
      private_class_method :line
    end
  end
end
