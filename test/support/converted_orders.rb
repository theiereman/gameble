require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/market/test/support/market_listings"

module ConvertedOrders
  extend ActiveSupport::Concern

  include MarketSettings
  include MarketListings

  included do
    setup do
      @seller = accounts_players(:player)
      open_market!
      @listing = listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one))
      @listed = Game::Market::CardListed.new(data: { listing_id: @listing.id, seller_id: @seller.id, card_season_id: @listing.card_season_id })
      @applied = Game::Market::WantedChoicesApplied.new(data: { seller_id: @seller.id, sales: [], listing_ids: [ @listing.id ], entrusted: [] })
    end
  end
end
