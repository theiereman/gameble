require_relative "market_wallets"
require "support/published_events"

# Bids placed through the operation, and the figures they leave, for the tests of the auction rules.
#
#   bid(@bidder, 300)                 # the listing under test, @listing
#   figures(@bidder)                  # [available, committed]
module MarketBidding
  include MarketWallets
  include PublishedEvents

  def bid(player, maximum, listing = @listing) = Game::Market::PlaceBid.new.call(player:, listing_id: listing.id, maximum:)
  def outcomes(player, listing = @listing) = Game::Market::Bid.where(listing_id: listing.id, player_id: player.id).order(:id).pluck(:outcome)

  def nothing_changes(listing = @listing, &)
    before = listing.reload.attributes
    assert_no_difference([ -> { Game::Market::Bid.count }, -> { Game::Market::LedgerEntry.count }, -> { Rails.configuration.event_store.read.count } ], &)
    assert_equal before, listing.reload.attributes
  end

  def bid_count = Game::Market::Bid.count

  # The ledger entries of a listing, oldest first.
  def entries_of(listing = @listing, player: nil, kind: nil)
    Game::Market::LedgerEntry.where({ listing_id: listing.id, player_id: player&.id, kind: }.compact).order(:id).to_a
  end
end
