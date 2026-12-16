module Game
  class DropFriendsAndTrades < Operation
    def initialize(cancel_open_trades: CancelOpenTrades.new)
      super()
      @cancel_open_trades = cancel_open_trades
    end

    def call(player:)
      player = step require_account(player)

      transaction do
        step @cancel_open_trades.call(player:)
        Invitation.where(sender_id: player.id).or(Invitation.where(recipient_id: player.id)).delete_all
        Friendship.of(player.id).delete_all
        step Squads::RemovePlayerFromSquad.new.call(player:)
        player
      end
    end

    class Silent < DropFriendsAndTrades
      def initialize(cancel_open_trades: CancelOpenTrades::Silent.new) = super
    end
  end
end
