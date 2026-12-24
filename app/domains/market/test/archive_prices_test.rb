require "test_helper"
require "support/market"
require "support/market_sales"

class Game::Market::ArchivePricesTest < ActiveSupport::TestCase
  include MarketSales
  include MarketSettings

  setup do
    @common = catalog_card_seasons(:common_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    @monday = Game::Market::ArchivePrices::FIRST_JUDGED_WEEK
    travel_to @monday + 9.hours
    @settings = open_market!(archive_price_rare: 100, archive_price_common: 5, archive_list_size: 4)
    @player = accounts_players(:player)
  end

  def prices(now = Time.current) = Game::Market::ArchivePrices.call(@settings, now:)

  def sell!(*amounts) = amounts.each_with_index { |amount, index| sold!(@rare, amount, sold_at: @monday - (index + 1).hours) }

  def coefficient(now) = Game::Market::ArchivePrices.week_coefficient(now)

  def withdraw!(card_season_id, at) = Game::Market::ArchiveWithdrawal.create!(player_id: @player.id, card_season_id:,
    purchase_token: SecureRandom.base58(24), price: 50, settings_id: @settings.id, created_at: at)

  def sell_editions!(count, week) = Catalog::CardSeasonFacts.call.order(:id).limit(count).pluck(:id).each { withdraw!(it, week + 1.day) }

  test "under five sales a rarity sells at twice its back-office reference, else its default, never under five times its entrustment value" do
    sell!(5_000, 6_000, 7_000, 8_000)

    assert_equal 250, prices[:rare], "twice 100 is under five times the entrustment value of 50"
    assert_equal 50, prices[:common], "twice 5 is under five times the entrustment value of 10"
    assert_equal 200, prices[:uncommon], "the default reference of 100"
    assert_equal 200, prices(@monday + 6.days)[:uncommon], "one price all week"
  end

  test "from five sales the reference is their median, the top and bottom tenth left out, sales of the week not counted" do
    sell!(100, 150, 150, 200, 9_000)
    sold!(@rare, 50_000, sold_at: @monday + 1.hour)

    assert_equal 300, prices[:rare]
    assert_equal 350, prices(@monday + 7.days)[:rare], "next Monday counts the sales of this week"
  end

  test "the coefficient stays at two until the Archives first sold a card" do
    assert_equal 2, coefficient(@monday + 10.weeks)
  end

  test "a week sold before the rule existed does not move the coefficient" do
    withdraw!(@common.id, @monday - 3.weeks)

    assert_equal 2, coefficient(@monday)
  end

  test "each Monday the coefficient follows the share of last week's list that found a buyer" do
    { 0 => 1.6, 1 => 2, 2 => 2, 3 => 2.4 }.each do |editions, expected|
      Game::Market::ArchiveWithdrawal.transaction do
        withdraw!(@common.id, @monday - 3.weeks)
        sell_editions!(editions, @monday)

        assert_equal 2, coefficient(@monday + 6.days), "one coefficient all week"
        assert_in_delta expected, coefficient(@monday + 1.week), 0.001, "#{editions} of 4 editions sold"
        raise ActiveRecord::Rollback
      end
    end
  end

  test "copies of one edition count once" do
    4.times { withdraw!(@common.id, @monday + it.hours) }

    assert_equal 2, coefficient(@monday + 1.week)
  end

  test "the coefficient never falls under one" do
    withdraw!(@common.id, @monday - 1.week)

    assert_equal 1, coefficient(@monday + 20.weeks)
  end

  test "the coefficient never passes ten, and the back-office hears of it" do
    20.times { sell_editions!(3, @monday + it.weeks) }

    assert_equal 10, coefficient(@monday + 20.weeks)
    assert Game::Market::ArchivePrices.at_ceiling?(@monday + 20.weeks)
  end

  test "an Epic or Legendary auction opens at the reference, never under five times the entrustment value" do
    assert_equal 1_650, Game::Market::ArchivePrices.reserve(@settings, :epic)
    assert_equal 5_000, Game::Market::ArchivePrices.reserve(@settings, :legendary)
  end
end
