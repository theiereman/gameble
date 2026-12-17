module Game
  module Conversations
    # The threads holding messages from the other player that the reader has not read: how many, and the newest one.
    module UnreadMessages
      Row = Data.define(:trade_token, :author_id, :newest_token, :count)

      PAST_POINTER = <<~SQL.squish.freeze
        game_messages.id > COALESCE((SELECT last_read_message_id FROM game_conversation_reads
          WHERE game_conversation_reads.conversation_id = game_messages.conversation_id AND game_conversation_reads.player_id = ?), 0)
      SQL
      private_constant :PAST_POINTER

      def self.call(player, limit:)
        newest = unread(player).group(:conversation_id).order(Arel.sql("MAX(game_messages.id) DESC")).limit(limit)
          .pluck(:conversation_id, Arel.sql("COUNT(*)"), Arel.sql("MAX(game_messages.id)"))
        return [] if newest.empty?

        messages = Message.where(id: newest.map(&:last)).index_by(&:conversation_id)
        trade_ids = Conversation.where(id: messages.keys).pluck(:id, :trade_id).to_h
        tokens = Trade.where(id: trade_ids.values).pluck(:id, :token).to_h
        newest.map do |conversation_id, count, _|
          message = messages.fetch(conversation_id)
          Row.new(trade_token: tokens.fetch(trade_ids.fetch(conversation_id)), author_id: message.author_id, newest_token: message.token, count:)
        end
      end

      def self.counts(player, conversation_ids)
        unread(player).where(conversation_id: conversation_ids).group(:conversation_id).count
      end

      def self.unread(player)
        mine = Trade.involving(player).select(:id)
        Message.where(conversation_id: Conversation.where(trade_id: mine).select(:id), hidden_at: nil).where.not(author_id: player.id)
          .where(PAST_POINTER, player.id)
      end
      private_class_method :unread
    end
  end
end
