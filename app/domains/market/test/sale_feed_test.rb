require "test_helper"
require "support/holdings"
require "support/market"
require "support/market_listings"
require "support/market_auctions"
require "support/market_bidding"
require_relative "../../game/test/support/sale_entries"

class Game::Market::SaleFeedTest < ActiveSupport::TestCase
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings
  include SaleEntries

  setup do
    @seller = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @settings = open_market!(feed_threshold_multiple: 10)
    @common = catalog_card_seasons(:common_card_one)
  end

  def record(card, price, listing_id: 1, buyer: @buyer)
    Game::RecordSale.call(listing_id:, buyer_id: buyer.id, card_season_id: card.id, price:, settings: @settings, at: Time.current)
  end

  def sell!(card, price)
    hold(@seller, card.id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: card, starting_price: price, ends_at: 1.day.from_now)
    fund!(@buyer, price)
    assert bid(@buyer, price).success?
    @listing.update_columns(ends_at: 1.minute.ago)
    assert Game::Market::CloseAuction.new.call(player: @seller, listing_id: @listing.id).success?
  end

  test "a sale of a common at the threshold times its minimum is an entry naming the buyer, the card and the rarity" do
    record(@common, 130)

    entry = sale_entry
    assert_equal [ @buyer.id, @common.id, 1, true, 1 ], [ entry.player_id, entry.card_season_id, entry.rarity, entry.notable, entry.listing_id ]
  end

  test "a sale just below the threshold is not an entry" do
    record(@common, 129)

    assert_equal 0, sale_entry_count
  end

  test "an epic or legendary sale is an entry at any price" do
    record(catalog_card_seasons(:legendary_card_one), 1)

    assert_equal [ 5 ], sale_entry_values(:rarity)
  end

  test "the threshold is read from the settings version given" do
    @settings = open_market!(feed_threshold_multiple: 2)

    record(@common, 26)

    assert_equal 1, sale_entry_count
  end

  test "a listing has one entry whatever happens twice" do
    2.times { record(@common, 200) }

    assert_equal 1, sale_entry_count
  end

  test "the database refuses a sale with no listing and an unknown kind" do
    now = Time.current
    row = { player_id: @buyer.id, card_season_id: @common.id, rarity: 1, notable: true, occurred_at: now, created_at: now, updated_at: now }

    [ row.merge(kind: "sale"), row.merge(kind: "auction", listing_id: 1) ].each do |refused|
      assert_raises(ActiveRecord::StatementInvalid) { insert_feed_entry!(refused) }
    end
  end

  test "the sale of a closed auction writes its entry in the sale's transaction" do
    sell!(@common, 300)

    entry = sale_entry
    assert_equal [ @listing.id, @buyer.id ], [ entry.listing_id, entry.player_id ]
  end

  test "a cheap sale at the close writes no entry" do
    sell!(@common, 30)

    assert_equal 0, sale_entry_count
  end

  test "a sale entry is listed whatever the buyer's visibility, unless the buyer is banned or deleted" do
    record(@common, 200)
    @buyer.update!(visibility: "private")
    viewer = accounts_players(:administrator)

    assert_equal [ @buyer.id ], Game::FeedEntries.call(viewer).map { it.player.id }
    assert_equal [ @buyer.id ], Game::FeedEntries.call(nil).map { it.player.id }

    @buyer.update_columns(banned_at: Time.current)
    assert_empty Game::FeedEntries.call(viewer)
    @buyer.update_columns(banned_at: nil, deleted_at: Time.current, steam_id: nil)
    assert_empty Game::FeedEntries.call(viewer)
  end

  test "the new entries of a listing and the entry by token follow the same rule" do
    record(@common, 200, listing_id: 7)
    @buyer.update!(visibility: "private")

    assert_equal [ @buyer.id ], Game::NewFeedEntries.call(listing_ids: [ 7 ]).map { it.player.id }
    assert_equal sale_entry, Game::VisibleFeedEntry.call(nil, sale_entry.token)

    @buyer.update_columns(banned_at: Time.current)
    assert_empty Game::NewFeedEntries.call(listing_ids: [ 7 ])
    assert_nil Game::VisibleFeedEntry.call(nil, sale_entry.token)
  end
end
