module Game
  module Market
    module Handlers
      module CountMarketEvents
        COUNTERS = {
          Game::Market::OrderPlaced => "market.order.placed",
          Game::Market::OrderServed => "market.order.served",
          Game::Market::OrderExpired => "market.order.expired",
          Game::Market::OrderCancelled => "market.order.cancelled",
          Game::Market::OrderWithdrawn => "market.order.withdrawn",
          Game::Market::ArchivePurchased => "market.archive.purchased",
          Game::Market::AuctionSold => "market.auction.sold",
          Game::Market::AuctionUnsold => "market.auction.unsold",
          Game::Market::WantedChoicesApplied => "market.wanted_choices.applied"
        }.freeze
        AMOUNTS = {
          Game::Market::OrderServed => [ "market.order.served.price", :price ],
          Game::Market::ArchivePurchased => [ "market.archive.purchased.price", :price ]
        }.freeze
        EVENTS = COUNTERS.keys.freeze

        def self.call(event)
          ActiveRecord.after_all_transactions_commit do
            Game::Handlers::Metrics.record(event, counter: COUNTERS.fetch(event.class), amount: AMOUNTS[event.class])
          end
        end
      end
    end
  end
end
