module Game
  module Market
    # The market's side of the subscriptions: the steps that follow a core handler, and its own events' handlers.
    module Subscriptions
      def self.subscribe(event_store, section)
        case section
        when :wanted_refresh then event_store.subscribe(Handlers::WantedRefresh, to: Handlers::WantedRefresh::EVENTS)
        when :notices then subscribe_notices(event_store)
        else Handlers::CoreSubscriptions.subscribe(event_store, section)
        end
      end

      def self.subscribe_notices(event_store)
        event_store.subscribe(Handlers::OutbidNotices, to: [ Game::Market::BidPlaced ])
        event_store.subscribe(Handlers::OutcomeNotices, to: [ Game::Market::AuctionSold, Game::Market::AuctionUnsold ])
        event_store.subscribe(Handlers::RemovalNotices, to: [ Game::Market::LeadVoided, Game::Market::ListingWithdrawn ])
        # A card listed on the market is noticed by the players whose goals miss it, before PlayerStream refreshes their bell.
        event_store.subscribe(Handlers::WantedNotices, to: [ Game::Market::CardListed, Game::Market::WantedChoicesApplied ])
        # An order's owner hears of its serving or expiry, and a listing above it is forgotten once the listing or the order ends.
        event_store.subscribe(Handlers::OrderNotices, to: Handlers::OrderNotices::EVENTS)
      end
      private_class_method :subscribe_notices
    end
  end
end
