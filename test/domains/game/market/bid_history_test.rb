require "test_helper"
require_relative "../../../support/holdings"
require_relative "../../../support/market"
require_relative "../../../support/market_listings"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_bidding"

class Game::Market::BidHistoryTest < ActiveSupport::TestCase
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @first = accounts_players(:moderator)
    @second = accounts_players(:administrator)
    @card = catalog_card_seasons(:common_card_one)
    open_market!(increment_basis_points: 500, soft_close_seconds: 180)
    hold(@seller, @card.id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: @card, starting_price: 200, ends_at: 1.day.from_now)
    [ @first, @second ].each { fund!(it, 1_000) }
  end

  def history(viewer = nil) = Game::Market::BidHistory.call(token: @listing.token, viewer:)

  def worked_example
    bid(@first, 300)
    bid(@second, 250)
    @listing.update_columns(ends_at: 1.minute.from_now)
    bid(@second, 400)
  end

  test "an unknown token reads nothing" do
    assert_equal [], Game::Market::BidHistory.call(token: "nope", viewer: nil)
  end

  test "a listing with no bid holds only its creation line" do
    lines = history

    assert_equal [ :created ], lines.map(&:kind)
    assert_equal @seller, lines.first.player
  end

  test "lines run newest first with the extension above the bid that caused it and the creation last" do
    worked_example

    lines = history

    assert_equal %i[extension bid covered bid created], lines.map(&:kind)
    assert_equal [ 315, 263, 200 ], lines.select { it.price }.map(&:price)
    assert_equal [ @second, @second, @first ], lines.select { it.price }.map(&:player)
    assert_not_nil lines.first.until
  end

  test "the open listing's leader is marked on the leading line only" do
    worked_example

    assert_equal [ true, false ], history.select { it.kind == :bid }.map(&:leading)
  end

  test "no line is marked once the listing is closed" do
    worked_example
    @listing.update_columns(status: "sold")

    assert history.none?(&:leading)
  end

  test "a raise line is visible to its owner alone" do
    bid(@first, 300)
    bid(@first, 350)

    assert_equal %i[bid created], history.map(&:kind)
    assert_equal %i[bid created], history(@second).map(&:kind)
    assert_equal %i[raise bid created], history(@first).map(&:kind)
    assert_equal @first, history(@first).first.player
  end

  test "a removed player is returned as a player whose name the component hides" do
    bid(@first, 300)
    @first.update_columns(banned_at: Time.current)

    assert history.find { it.kind == :bid }.player.removed?
  end

  test "a voided line is visible to every viewer and carries no player" do
    bid(@first, 300)
    Game::Market::Bid.create!(listing: @listing, player: @first, maximum: 300, price_after: 200, outcome: "voided")

    [ nil, @second, @first ].each do |viewer|
      lines = history(viewer)
      assert_equal %i[voided bid created], lines.map(&:kind)
      assert_nil lines.first.player
    end
  end

  test "no statement selects a maximum from the bids" do
    worked_example
    statements = []
    subscriber = ->(*, payload) { statements << payload[:sql] }

    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") { history(@first) }

    bids = statements.select { it.include?("game_market_bids") }
    assert_not_empty bids
    assert bids.none? { it.include?("maximum") }
  end

  test "a bid the leader's maximum already covered reads as the leader keeping the lead" do
    bid(@first, 300)
    bid(@second, 300)

    lines = history
    assert_equal %i[covered bid created], lines.map(&:kind)
    assert_equal [ @second, @first, 300 ], [ lines.first.player, lines.first.leader, lines.first.price ]
    assert lines[1].leading
  end

  test "the leader named on a covered bid is the one leading when it came, not today's" do
    third = Accounts::Player.create!(steam_id: "76561197960287999")
    fund!(third, 1_000)
    bid(@first, 300)
    bid(@second, 250)
    bid(third, 400)

    covered = history.find { it.kind == :covered }
    assert_equal [ @second, @first ], [ covered.player, covered.leader ]
  end

  test "a covered bid still reads as covered once the auction is settled" do
    bid(@first, 400)
    bid(@second, 300)
    @listing.update_columns(ends_at: 1.minute.ago)
    Game::Market::CloseAuction.new.call(player: @seller, listing_id: @listing.id)

    lines = history
    assert_equal %i[covered bid created], lines.map(&:kind)
    assert_equal [ @second, @first ], [ lines.first.player, lines.first.leader ]
  end
end
