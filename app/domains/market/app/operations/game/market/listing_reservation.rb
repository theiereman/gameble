module Game
  module Market
    module ListingReservation
      private

      def release_reservation(listing, now)
        return ArchiveStock.give_back(listing.card_season_id, now) unless listing.seller_id

        holding = TradeLocks.copies(listing.seller_id, [ listing.card_season_id ])[listing.card_season_id]
        return unless holding

        Game::MoveCopies.call(player_id: listing.seller_id, released: { holding.card_season_id => 1 }, now:)
      end
    end
  end
end
