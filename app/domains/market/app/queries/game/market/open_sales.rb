module Game
  module Market
    # How many sales a player has open, an ended one not yet closed included; read under the seller's bank lock to hold a limit.
    module OpenSales
      def self.call(player) = Listing.open_now.where(seller_id: player.id).count

      def self.card_season_ids(player) = Listing.open_now.where(seller_id: player.id).pluck(:card_season_id)

      def self.room(player) = [ Capacity.limit(player, :sale) - call(player), 0 ].max
    end
  end
end
