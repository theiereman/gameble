require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/market/test/support/market_auctions"
require_relative "../../app/domains/market/test/support/market_listings"
require_relative "../../app/domains/game/test/support/holdings"

module SoldAuction
  extend ActiveSupport::Concern

  include MarketSettings
  include MarketAuctions
  include MarketListings
  include Holdings

  included do
    setup do
      @seller = accounts_players(:player)
      @winner = accounts_players(:moderator)
      @card = catalog_card_seasons(:common_card_one)
      open_market!
      hold(@seller, @card.id, 1, reserved: 1)
      @listing = listing!(seller: @seller, card_season: @card, starting_price: 20_000, ends_at: 1.minute.ago)
      fund!(@winner, 50_000)
      lead!(@listing, @winner, 40_000, price: 31_500)
    end
  end

  def close = Game::Market::CloseAuction.new.call(player: @seller, listing_id: @listing.id)
end
