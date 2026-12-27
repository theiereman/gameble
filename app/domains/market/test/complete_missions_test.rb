require "test_helper"
require "support/holdings"
require "support/market"
require "support/market_auctions"
require "support/market_listings"
require "support/market_orders"
require_relative "../../game/test/support/mission_records"

# The two missions the market counts: the copies entrusted, dated on the mint entry, and the sales opened, whatever became of them.
class Game::Market::CompleteMissionsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSettings
  include MissionRecords

  setup do
    @player = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @common = catalog_card_seasons(:common_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    open_on(mission_day("entrust", "sale"))
    @settings = open_market!
    hold(@player, @common.id, 9)
    hold(@player, @uncommon.id, 2)
    hold(@player, @rare.id, 2)
  end

  attr_reader :common, :uncommon, :rare

  def open_on(day)
    @day = day
    travel_to(day.in_time_zone("UTC") + 9.hours)
  end

  def entrust(copies) = Game::Market::EntrustCards.new.call(player: @player, lines: copies.transform_keys(&:id), settings_token: @settings.token).value!

  def validate_wanted(*lines) = Game::Market::ApplyWantedChoices.new.call(player: @player, lines:, settings_token: @settings.token).value!
  def entrusted_line(card, copies) = { card_season_id: card.id, copies:, choice: "entrust" }
  def sold_line(card, copies: 1) = { card_season_id: card.id, copies:, choice: "auction", starting_price: 800, duration_hours: 24 }

  def list = Game::Market::ListCard.new.call(player: @player, card_season_id: @rare.id, starting_price: 800, duration_hours: 24, settings_token: @settings.token).value!

  def completed = mission_completions(@player).map { [ it.mission, it.period_start, it.completed_at ] }
  def minted_at = Game::Market::LedgerEntry.where(player_id: @player.id, kind: "mint").maximum(:created_at)

  test "three copies entrusted then two finish the mission, recorded at the time of the last mint" do
    record_missions { entrust({ @common => 3 }) }
    assert_equal "3 / 5", mission_progress(@player, "entrust")
    assert_empty completed

    travel(1.hour)
    entrust({ @common => 1, @uncommon => 1 })
    assert_equal "5 / 5", mission_progress(@player, "entrust")
    record_missions
    assert_equal [ [ "entrust", @day, minted_at ] ], completed
  end

  {
    "five copies of one card" => ->(test) { test.entrust({ test.common => 5 }) },
    "five copies on the wanted table" => ->(test) { test.validate_wanted(test.entrusted_line(test.common, 3), test.entrusted_line(test.uncommon, 2)) },
    "two copies in the form and three on the wanted table" => ->(test) { test.entrust({ test.common => 2 }) && test.validate_wanted(test.entrusted_line(test.common, 3)) }
  }.each do |copies, entrusting|
    test "#{copies} finish the entrustment mission" do
      entrusting.call(self)

      assert_equal "5 / 5", mission_progress(@player, "entrust")
      record_missions
      assert_equal [ [ "entrust", @day, minted_at ] ], completed
    end
  end

  test "the copies the day's cap keeps out do not count" do
    fund!(@player, @settings.daily_cap - 3 * @settings.entrustment(:common))

    assert_equal 3, entrust({ @common => 5 }).copies

    assert_equal "3 / 5", mission_progress(@player, "entrust")
  end

  test "an entrustment made the same day before its copies were dated does not count" do
    fund!(@player, 5 * @settings.entrustment(:common))

    assert_equal "0 / 5", mission_progress(@player, "entrust")
  end

  def list_above_an_order
    fund!(@buyer, 10_000)
    order = order!(@buyer, @rare, 900)
    list
    assert_equal "bid", order.reload.status
  end

  def list_then_cancel = Game::Market::CancelListing.new.call(player: @player, listing_id: list.id).value!

  {
    "opened from the form" => ->(test) { test.list },
    "opened from the wanted table" => ->(test) { test.validate_wanted(test.sold_line(test.rare)) },
    "that goes at once to a waiting order" => ->(test) { test.list_above_an_order },
    "cancelled just after" => ->(test) { test.list_then_cancel }
  }.each do |sale, opening|
    test "a sale #{sale} finishes the sale mission" do
      fund!(@player, 1_000)
      opening.call(self)

      assert_equal "1 / 1", mission_progress(@player, "sale")
      record_missions
      assert_equal [ [ "sale", @day, listing_of(@player).created_at ] ], completed
    end
  end

  test "one validation of the wanted table moves both missions, each once" do
    fund!(@player, 1_000)
    validate_wanted(sold_line(@rare, copies: 2), entrusted_line(@common, 5))

    assert_equal [ [ "entrust" ], [ "sale" ] ], mission_completion_jobs.map { it["arguments"].second }.sort
    record_missions
    assert_equal %w[entrust sale], completed.map(&:first).sort
  end

  test "nothing is enqueued on a day without the two missions, nor for a sale of the Archives" do
    Game::Market::Handlers::CompleteMissions.call(Game::Market::CardListed.with(listing_id: listing!(seller: nil, card_season: @rare).id, seller_id: nil, card_season_id: @rare.id))
    assert_empty mission_completion_jobs

    fund!(@player, 1_000)
    open_on(mission_day_without("entrust", "sale", from: @day))
    validate_wanted(sold_line(@rare), entrusted_line(@common, 5))
    assert_empty mission_completion_jobs
  end

  test "the port counts one player's copies and sales within the window, its end left out" do
    window = @day.in_time_zone("UTC")...@day.next_day.in_time_zone("UTC")
    { window.begin => 1, window.end - 1.second => 2, window.end => 4 }.each do |at, copies|
      travel_to(at)
      entrust({ @common => copies })
      listing!(seller: @player, card_season: @rare)
    end

    assert_equal [ 3, 2 ], [ Game::MarketPort.entrusted_copies(@player, window:), Game::MarketPort.listings_opened(@player, window:) ]
    assert_equal [ 0, 0 ], [ Game::MarketPort.entrusted_copies(@buyer, window:), Game::MarketPort.listings_opened(@buyer, window:) ]
  end
end
