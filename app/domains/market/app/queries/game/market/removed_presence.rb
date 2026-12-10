module Game
  module Market
    module RemovedPresence
      def self.sellers
        Listing.open_now.where(seller_id: removed_ids).pluck(:id, :seller_id)
      end

      def self.orders
        Order.where(status: "open", player_id: removed_ids).pluck(:id, :player_id)
      end

      def self.wallets
        Wallet.where("available > 0 AND committed = 0").where(player_id: Accounts::PlayerDirectory.call.where.not(deleted_at: nil).select(:id))
          .where.not(player_id: Listing.open_now.select(:seller_id)).where.not(player_id: Listing.open_now.where.not(leader_id: nil).select(:leader_id)).pluck(:player_id)
      end

      def self.leaders(now: Time.current)
        Listing.open_now.where(ends_at: now..).where(leader_id: removed_ids).pluck(:id, :seller_id)
      end

      def self.removed_ids = Accounts::PlayerDirectory.call.removed.select(:id)
      private_class_method :removed_ids
    end
  end
end
