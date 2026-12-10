require "test_helper"
require_relative "../../support/market"
require_relative "../../support/market_auctions"
require_relative "../../support/market_listings"
require_relative "../../support/market_orders"
require_relative "../../../app/domains/game/test/support/sale_entries"
require_relative "../../../app/domains/game/test/support/removal_records"
require_relative "../../../app/domains/game/test/support/capacity_slots"
require_relative "../../../app/domains/market/test/support/market_account_reads"
require_relative "../../../app/domains/market/test/support/market_archive"
require_relative "../../../app/domains/market/test/support/market_notices"
require_relative "../../../app/domains/market/test/support/market_signals"
require_relative "../../../app/domains/market/test/support/market_wallets"

class Game::ReleasePlayerMarketTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSettings
  include SaleEntries
  include RemovalRecords
  include CapacitySlots
  include MarketAccountReads
  include MarketArchive
  include MarketNotices
  include MarketSignals
  include MarketWallets

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
    open_market!
    @listing = listing!(seller: @other, card_season: catalog_card_seasons(:common_card_one))
  end

  test "the deletion erases the player's market notices and keeps the notices of others that name them" do
    market_notice!(player_id: @player.id, listing_id: @listing.id, kind: "outbid", other_player_id: @other.id, amount: 5)
    market_notice!(player_id: @other.id, listing_id: @listing.id, kind: "outbid", other_player_id: @player.id, amount: 5)

    assert Accounts::DeletePlayer.new.call(player: @player).success?

    assert_equal [ @other.id ], noticed_player_ids
  end

  test "the sale entries naming the buyer go with the feed entries" do
    Game::RecordSale.call(listing_id: @listing.id, buyer_id: @player.id, card_season_id: catalog_card_seasons(:rare_card_one).id, price: 10_000_000,
      settings: Game::Market::CurrentSettings.call, at: Time.current)
    assert_equal 1, feed_entry_count(player_id: @player.id, kind: "sale")

    assert Game::ReleasePlayer.new.call(player: @player).success?

    assert_equal 0, feed_entry_count(kind: "sale", listing_id: @listing.id)
  end

  test "the wallet and the ledger stay so the balance can still be forfeited" do
    fund!(@player, 1_000)

    assert Game::ReleasePlayer.new.call(player: @player).success?

    assert_equal 1_000, wallet(@player).available
  end

  test "after the deletion and the presence job, no wanted, tied-account or slot row names the player; orders, withdrawals and entries keep them" do
    card = catalog_card_seasons(:rare_card_one)
    settings = Game::Market::CurrentSettings.call
    fund!(@player, 5_000)
    order = order!(@player, card, 900)
    withdrawal!(@player, card, settings_id: settings.id, price: 100)
    own_slots(@player, kind: :goal, bought: 1)
    tie_accounts!(@player, @other, "one_way_trades")

    assert Accounts::DeletePlayer.new.call(player: @player).success?
    performing_wanted_refreshes
    drop_market_presence!

    assert_equal "withdrawn", order.reload.status
    assert_equal [ 0, 0 ], figures(@player)
    assert_equal 0, wanted_count(@player)
    assert_equal 0, tied_account_count(@player)
    assert_equal 0, capacity_slot_count(player_id: @player.id)
    assert_equal [ @player.id ], order_player_ids(order)
    assert_equal 1, withdrawal_count_of(@player)
    assert_equal %w[forfeit hold mint release], ledger_kinds(@player)
  end
end
