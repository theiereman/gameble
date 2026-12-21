module Game
  module Conversations
    # Moves a player's read pointer of a trade's thread to the newest message they can see, so the bell stops counting them.
    class MarkConversationRead < Operation
      include TradeSteps

      def call(player:, trade_token:)
        player = step require_player(player)

        transaction do
          trade = step find_trade_by_token(player, trade_token)
          conversation = Conversation.find_by(trade_id: trade.id)
          if conversation
            moved = step write(player, conversation)
            step publish(ThreadRead.new(data: { player_id: player.id, conversation_token: conversation.token }), stream_name: stream_name(player.id)) if moved
          end
          trade
        end
      end

      private

      def write(player, conversation)
        newest = conversation.messages.shown_to(player).maximum(:id)
        return Success(false) unless newest

        before = ConversationRead.where(conversation_id: conversation.id, player_id: player.id).pick(:last_read_message_id).to_i
        return Success(false) if newest <= before

        ConversationRead.upsert({ conversation_id: conversation.id, player_id: player.id, last_read_message_id: newest }, unique_by: %i[conversation_id player_id],
          on_duplicate: Arel.sql("last_read_message_id = GREATEST(COALESCE(game_conversation_reads.last_read_message_id, 0), EXCLUDED.last_read_message_id), updated_at = EXCLUDED.updated_at"))
        Success(true)
      end
    end
  end
end
