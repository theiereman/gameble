module Game
  module Market
    module Handlers
      module SaleFeed
        EVENTS = [ Game::Market::AuctionSold, Game::Market::OrderServed, Game::Market::WantedChoicesApplied ].freeze

        def self.call(event)
          settings = CurrentSettings.call
          at = event.metadata[:timestamp] || Time.current
          sales(event).each { Game::FeedEntry.record_sale(**it, settings:, at:) }
        end

        def self.sales(event)
          data = event.data
          case event
          when Game::Market::AuctionSold
            [ { listing_id: data.fetch(:listing_id), buyer_id: data.fetch(:winner_id), card_season_id: data.fetch(:card_season_id), price: data.fetch(:final_price) } ]
          when Game::Market::OrderServed
            [ order_sale(data) ]
          when Game::Market::WantedChoicesApplied
            data.fetch(:sales).map { order_sale(it) }.sort_by { [ it[:buyer_id], it[:order_id] ] }
          end
        end
        private_class_method :sales

        def self.order_sale(sale) = %i[order_id buyer_id card_season_id price].index_with { sale.fetch(it) }
        private_class_method :order_sale
      end
    end
  end
end
