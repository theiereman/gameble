require "test_helper"
require_relative "../../../support/holdings"
require_relative "../../../support/market"
require_relative "../../../support/market_listings"
require_relative "../../../support/singleton_stub"

class Game::Market::ListCardTest < ActiveSupport::TestCase
  include Holdings
  include MarketListings
  include MarketSettings
  include SingletonStub
  include ActiveJob::TestHelper

  setup do
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    @settings = open_market!
    @minimum = @settings.minimum_price_rare
    @stamp = @settings.stamp_rare
    fund(@player, 1_000)
    hold(@player, @rare.id, 1)
  end

  def fund(player, amount)
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: player.id, amount:, settings_id: @settings.id))
  end

  def list(card_season_id: @rare.id, starting_price: @minimum, duration_hours: 24, token: @settings.token, player: @player)
    Game::Market::ListCard.new.call(player:, card_season_id:, starting_price:, duration_hours:, settings_token: token)
  end

  def holding = Game::Holding.find_by!(player_id: @player.id, card_season_id: @rare.id)

  def wallet = Game::Market::Wallet.find_by!(player_id: @player.id)

  def nothing_moves(&)
    assert_no_difference([ -> { Game::Market::Listing.count }, -> { Game::Market::LedgerEntry.count }, -> { Game::Holding.sum(:reserved) } ], &)
  end

  def refused(code, **arguments)
    nothing_moves { assert_equal code, list(**arguments).failure }
  end

  test "a free copy becomes one open listing, reserved, stamped, with one event" do
    result = nil
    assert_difference [ -> { Game::Market::Listing.count }, -> { Game::Market::LedgerEntry.count } ], 1 do
      travel_to(Time.utc(2026, 11, 10, 12)) { result = list(starting_price: @minimum, duration_hours: 12) }
    end

    listing = result.value!
    assert_equal [ @player.id, @rare.id, @settings.id, @minimum, 12, @minimum, nil, "open" ],
      listing.values_at(:seller_id, :card_season_id, :settings_id, :starting_price, :duration_hours, :current_price, :leader_id, :status)
    assert_equal Time.utc(2026, 11, 11, 0), listing.ends_at
    assert_equal 24, listing.token.size
    assert_equal 1, holding.reserved
    assert_equal 1_000 - @stamp, wallet.available
    stamp = Game::Market::LedgerEntry.find_by!(listing_id: listing.id)
    assert_equal [ "stamp", -@stamp, @player.id, @settings.id ], stamp.values_at(:kind, :available_delta, :player_id, :settings_id)
    published = Rails.configuration.event_store.read.stream(Game::Operation.stream_name(@player.id)).of_type([ Game::Market::CardListed ]).to_a
    assert_equal [ { listing_id: listing.id, seller_id: @player.id, card_season_id: @rare.id, converted: [] } ], published.map(&:data)
  end

  test "an only copy can be listed, and the reserved copy is then refused to entrust and to trade" do
    assert list.success?
    assert_equal :not_enough_copies, Game::Market::EntrustCards.new.call(player: @player, lines: { @rare.id => 1 }, settings_token: @settings.token).failure
    assert_equal :copy_not_free, list.failure
  end

  test "the seller's balance job is enqueued after commit, and none for a refusal" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, balance: true } ] ]) { list.value! }
    assert_no_enqueued_jobs(only: PlayerStreamJob) { list(starting_price: 1) }
  end

  test "a closed or never opened market refuses" do
    close_market!
    refused :market_closed
    forget_market!
    refused :market_closed
  end

  test "a stale form is refused" do
    refused :amounts_changed, token: "stale"
  end

  test "a card-season without a rarity cannot be listed" do
    Catalog::CardSeason.where(id: @rare.id).update_all(rarity: nil)
    refused :no_rarity
  end

  test "a Common or an Uncommon is not sold, whatever its price" do
    %i[common uncommon].each do |rarity|
      edition = catalog_card_seasons(:"#{rarity}_card_one")
      hold(@player, edition.id, 1)

      refused :rarity_not_sold, card_season_id: edition.id, starting_price: @settings.minimum_price(rarity)
    end
    assert_equal "The market sells Rare cards and above. Entrust this card or trade it with a friend.", Game::Market::ListCard.failure_message(:rarity_not_sold)
  end

  def open_sales!(count, seller: @player, status: "open", ends_at: 1.day.from_now)
    count.times { listing!(seller:, card_season: @rare, starting_price: @minimum, status:, ends_at:) }
  end

  test "a sixth sale is refused with five open, an ended one not yet closed counting as open" do
    open_sales!(4)
    open_sales!(1, ends_at: 1.minute.ago)

    refused :sale_slots_full
    assert_equal "All your sale slots are taken: a sale that ends, is cancelled or is withdrawn frees one.", Game::Market::ListCard.failure_message(:sale_slots_full)
  end

  test "a bought slot opens the sixth sale, and the seventh is refused" do
    holding.update!(quantity: 3)
    open_sales!(5)
    Game::CapacitySlot.create!(player_id: @player.id, kind: "sale", bought: 1)

    assert list.success?
    refused :sale_slots_full
  end

  test "a sale ended, cancelled or withdrawn frees its slot, and neither another seller's sales nor the Archives' count" do
    open_sales!(4)
    open_sales!(3, status: "sold")
    open_sales!(3, status: "cancelled")
    open_sales!(3, status: "withdrawn")
    open_sales!(5, seller: accounts_players(:moderator))
    open_sales!(5, seller: nil)

    assert_equal [ 4, 1 ], [ Game::Market::OpenSales.call(@player), Game::Market::OpenSales.room(@player) ]
    assert list.success?
  end

  test "a cancelled sale makes room for the next one" do
    holding.update!(quantity: 2)
    open_sales!(4)
    listing = list.value!
    refused :sale_slots_full

    Game::Market::CancelListing.new.call(player: @player, listing_id: listing.id).value!

    assert list.success?
  end

  test "a seller above the limit keeps their sales and opens no other" do
    open_sales!(7)

    refused :sale_slots_full
    assert_equal [ 7, 0 ], [ Game::Market::OpenSales.call(@player), Game::Market::OpenSales.room(@player) ]
  end

  test "no holding, or a copy already reserved, is not free" do
    refused :copy_not_free, card_season_id: catalog_card_seasons(:legendary_card_one).id, starting_price: @settings.minimum_price_legendary
    holding.update_columns(reserved: 1)
    refused :copy_not_free
  end

  test "every price rule refuses" do
    refused :start_below_minimum, starting_price: @minimum - 1
    refused :invalid_price, starting_price: 0
    refused :invalid_price, starting_price: "abc"
    refused :invalid_price, starting_price: "12.5"
    refused :invalid_price, starting_price: "0x40"
    refused :invalid_price, starting_price: "1_000"
    refused :invalid_price, starting_price: -4
  end

  test "an amount above the bigint maximum is a refusal, never a range error" do
    refused :invalid_price, starting_price: 99_999_999_999_999_999_999
  end

  test "the bigint maximum passes the normalisation and meets the other rules" do
    maximum = Game::Market::PriceAmount::MAX_AMOUNT
    Game::Market::Wallet.where(player_id: @player.id).update_all(available: 0)
    refused :stamp_not_covered, starting_price: maximum
  end

  test "a duration outside the version's three is refused" do
    refused :invalid_duration, duration_hours: 5
    refused :invalid_duration, duration_hours: "soon"
  end

  test "a stamp the wallet does not cover is refused, and a missing wallet reads as zero" do
    Game::Market::Wallet.where(player_id: @player.id).update_all(available: @stamp - 1)
    refused :stamp_not_covered
    stranger = Accounts::Player.create!(steam_id: "76561198000002222", persona_name: "Bob")
    hold(stranger, @rare.id, 1)
    nothing_moves { assert_equal :stamp_not_covered, list(player: stranger).failure }
  end

  test "a deadlock answers market_busy and rolls everything back" do
    stub_singleton(Game::Market::Ledger, :post, ->(_entries) { raise ActiveRecord::Deadlocked }) do
      nothing_moves { assert_equal :market_busy, list.failure }
    end
    assert_equal 0, holding.reserved
  end

  test "a banned player cannot list" do
    nothing_moves { assert_equal :player_required, list(player: accounts_players(:banned)).failure }
  end
end
