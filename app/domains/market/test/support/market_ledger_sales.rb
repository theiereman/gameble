require_relative "market_sales"
require_relative "market_settings"

# Settled sales written through the ledger at a given time, as an auction settles them: the buyer's hold and purchase, the seller's
# gross sale and its commission, all on one sold listing.
module MarketLedgerSales
  include MarketSettings
  include MarketSales

  def ledger_sale!(seller, buyer, price, at:)
    settings = @ledger_sale_settings ||= open_market!
    listing = sold!(catalog_card_seasons(:common_card_one), price, sold_at: at, seller:, buyer:, settings:)
    entry = ->(player, kind, available, committed = 0) do
      Game::Market::Ledger::Entry.new(player_id: player.id, kind:, available_delta: available, committed_delta: committed, listing_id: listing.id, settings_id: settings.id)
    end
    commission = Game::Market::AuctionMath.commission(price, settings.commission_basis_points)
    travel_to(at) do
      Game::Market::Ledger.post([ Game::Market::Mint.credit(player_id: buyer.id, amount: price, settings_id: settings.id), entry.(buyer, :hold, -price, price),
        entry.(buyer, :purchase, 0, -price), entry.(seller, :sale, price), entry.(seller, :commission, -commission) ])
    end
  end
end
