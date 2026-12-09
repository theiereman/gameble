require "test_helper"
require_relative "../../../support/market"
require_relative "../../../support/market_listings"

# Game::Market::Handlers::OutbidNotices and OutcomeNotices: the bell line of each player an auction event names.
class Game::Market::NoticeHandlersTest < ActiveSupport::TestCase
  include MarketListings
  include MarketSettings

  setup do
    open_market!
    @seller = accounts_players(:player)
    @winner = accounts_players(:moderator)
    @loser = accounts_players(:administrator)
    @listing = listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one))
  end

  def bid(data) = Game::Market::BidPlaced.new(data: { listing_id: @listing.id, bidder_id: @winner.id, **data })

  def sold(data = {}) = Game::Market::AuctionSold.new(data: { listing_id: @listing.id, seller_id: @seller.id, winner_id: @winner.id, final_price: 700, **data })

  def unsold(data = {}) = Game::Market::AuctionUnsold.new(data: { listing_id: @listing.id, seller_id: @seller.id, **data })

  def notices = Game::Market::Notice.where(listing_id: @listing.id).order(:kind).map { [ it.player_id, it.kind, it.other_player_id, it.amount ] }

  test "an outbid player is told who outbid them and what was released" do
    Game::Market::Handlers::OutbidNotices.call(bid(outbid_player_id: @loser.id, outbid_released: 450))

    assert_equal [ [ @loser.id, "outbid", @winner.id, 450 ] ], notices
  end

  test "a first bid and a bidder raising their own lead tell no one" do
    Game::Market::Handlers::OutbidNotices.call(bid(outbid_player_id: nil))
    Game::Market::Handlers::OutbidNotices.call(bid(outbid_player_id: @winner.id))

    assert_empty notices
  end

  test "a player outbid twice on a listing keeps one line, the latest" do
    Game::Market::Handlers::OutbidNotices.call(bid(outbid_player_id: @loser.id, outbid_released: 450))
    Game::Market::Handlers::OutbidNotices.call(bid(outbid_player_id: @loser.id, outbid_released: 600))

    assert_equal [ [ @loser.id, "outbid", @winner.id, 600 ] ], notices
  end

  test "a sale tells the winner the price and the seller what the ledger paid after commission" do
    Game::Market::LedgerEntry.insert_all!([
      { player_id: @seller.id, kind: "sale", available_delta: 700, listing_id: @listing.id, settings_id: @listing.settings_id, created_at: Time.current },
      { player_id: @seller.id, kind: "commission", available_delta: -35, listing_id: @listing.id, settings_id: @listing.settings_id, created_at: Time.current }
    ])

    Game::Market::Handlers::OutcomeNotices.call(sold)

    assert_equal [ [ @seller.id, "sold", nil, 665 ], [ @winner.id, "won", nil, 700 ] ], notices
  end

  test "a sale of a listing whose seller is gone tells the winner only" do
    Game::Market::Handlers::OutcomeNotices.call(sold(seller_id: nil))

    assert_equal [ [ @winner.id, "won", nil, 700 ] ], notices
  end

  test "an unsold auction tells its seller, and no one when the seller is gone" do
    Game::Market::Handlers::OutcomeNotices.call(unsold(seller_id: nil))
    assert_empty notices

    Game::Market::Handlers::OutcomeNotices.call(unsold)

    assert_equal [ [ @seller.id, "unsold", nil, nil ] ], notices
  end

  test "a removed player gets no line" do
    @winner.update_columns(banned_at: Time.current)

    Game::Market::Handlers::OutcomeNotices.call(sold)

    assert_equal [ [ @seller.id, "sold", nil, 0 ] ], notices
  end

  test "the handlers are subscribed to the events they read" do
    outbid = Game::Market::Handlers::OutbidNotices
    outcome = Game::Market::Handlers::OutcomeNotices
    subscribers = ->(event) { Rails.configuration.event_store.subscribers_for(event) }

    assert_includes subscribers.(Game::Market::BidPlaced), outbid
    assert_includes subscribers.(Game::Market::AuctionSold), outcome
    assert_includes subscribers.(Game::Market::AuctionUnsold), outcome
  end
end
