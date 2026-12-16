module Game
  module Conversations
    # A message as the reporter was shown it, with the player who wrote it: only a thread the reporter takes part in, only the other player's words.
    module MessageForReport
      Subject = Data.define(:player, :token, :text, :trade_token)

      def self.call(reporter, message_token)
        message = Message.find_by(token: message_token) if message_token.is_a?(String)
        return not_found unless message && reporter && message.author_id != reporter.id && message.hidden_at.nil?

        trade = Trade.find_by(id: message.conversation.trade_id)
        return not_found unless trade && [ trade.proposer_id, trade.recipient_id ].include?(reporter.id)

        author = Accounts::PlayerDirectory.call.find_by(id: message.author_id)
        author ? Dry::Monads::Success(Subject.new(player: author, token: message.token, text: message.body, trade_token: trade.token)) : not_found
      end

      def self.not_found = Dry::Monads::Failure(:message_not_found)
      private_class_method :not_found
    end
  end
end
