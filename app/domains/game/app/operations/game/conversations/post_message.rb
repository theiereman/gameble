module Game
  module Conversations
    class PostMessage < Operation
      include TradeSteps

      MAX_LENGTH = 1_000
      MAX_MESSAGES_PER_AUTHOR = 250

      def call(player:, trade_token:, body:, now: Time.current)
        player = step require_player(player)
        body = step clean(body)

        transaction do
          trade = step find_trade_by_token(player, trade_token)
          trade = step lock_open(trade, now)
          conversation = Conversation.create_or_find_by!(trade_id: trade.id, kind: "trade")
          conversation.lock!
          other = step connected_participant(player, conversation)
          step room_left(conversation, player)
          message = Message.create!(conversation:, author_id: player.id, body:)
          step publish(MessagePosted.new(data: { conversation_token: conversation.token, message_token: message.token, trade_token: trade.token,
            author_id: player.id, player_ids: [ player.id, other.id ] }), stream_name: stream_name(player.id))
          message
        end
      end

      private

      def clean(body)
        text = body.is_a?(String) ? body.strip : ""
        return Failure(:message_empty) if text.empty?

        text.length > MAX_LENGTH ? Failure(:message_too_long) : Success(text)
      end

      def lock_open(trade, now)
        trade = Trade.lock("FOR SHARE").find(trade.id)
        trade.open? && !trade.expired?(now) ? Success(trade) : Failure(:trade_not_open)
      end

      def connected_participant(player, conversation)
        Accounts::PlayerDirectory.call.where(id: player.id).lock("FOR SHARE").to_a
        standing = Accounts::PlayersInGoodStanding.call(Participants.for(conversation).map(&:id))
        other = standing.find { it.id != player.id }
        author_standing = standing.any? { it.id == player.id }
        author_standing && other && Connections.connected?(player, other) ? Success(other) : Failure(:not_connected)
      end

      def room_left(conversation, player)
        conversation.messages.where(author_id: player.id).count >= MAX_MESSAGES_PER_AUTHOR ? Failure(:too_many_messages) : Success()
      end
    end
  end
end
