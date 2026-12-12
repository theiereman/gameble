require "test_helper"
require "support/holdings"
require "support/market"
require "support/market_auctions"
require "support/market_orders"
require_relative "../../catalog/test/support/season_records"
require_relative "../../catalog/test/support/card_seasons"

class Game::Market::WantedTableTest < ActiveSupport::TestCase
  include Holdings
  include MarketAuctions
  include MarketOrders
  include MarketSettings
  include SeasonRecords
  include CardSeasons

  setup do
    @settings = open_market!(first_opened_at: 1.day.ago)
    @seller = accounts_players(:player)
    @seeker = accounts_players(:moderator)
    @buyer = accounts_players(:administrator)
    @rare = catalog_card_seasons(:rare_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @legendary = catalog_card_seasons(:legendary_card_one)
  end

  def want_by_goal(player, card_season) = Game::Market::Wanted.insert_all([ { player_id: player.id, card_id: card_season.card_id, reason: "goal", rarities: nil } ])

  def place(player, card_season, price)
    fund!(player, price)
    order = order!(player, card_season, price)
    Game::Market::RebuildWanted.new.call(player:).value!
    order
  end

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  def table(copies) = Game::Market::WantedTable.call(@seller, copies: copies.transform_keys(&:id), settings: @settings)

  test "a line carries its seekers, its average, its amounts and the prices of the orders that would back its auction, best first" do
    hold(@seller, @rare.id, 3)
    want_by_goal(@seeker, @rare)
    place(@seeker, @rare, 800)
    place(@buyer, @rare, 900)
    Game::Market::EditionPrice.create!(card_season_id: @rare.id, average: 1_000, sales_used: 5)

    line = table(@rare => 2).sole

    assert_equal [ @rare.id, ref(@rare), :rare, 2, 2, [ 900, 800 ], 900, 1_000 ],
      [ line.card_season_id, line.ref, line.rarity, line.copies, line.seekers, line.backing, line.best_price, line.price.average ]
    assert_equal [ @settings.entrustment(:rare), @settings.minimum_price(:rare), @settings.stamp(:rare) ], [ line.value, line.minimum, line.stamp ]
  end

  test "a line no order reaches has no best price" do
    hold(@seller, @epic.id)
    place(@buyer, @epic, @settings.minimum_price(:epic) - 1)

    assert_equal [ [], nil ], table(@epic => 1).sole.then { [ it.backing, it.best_price ] }
  end

  test "lines come best order first, none last, then the most seekers, the highest value and the ref" do
    [ @rare, @epic, @legendary ].each { hold(@seller, it.id) }
    place(@buyer, @rare, 300)
    want_by_goal(@seeker, @epic)
    want_by_goal(@seeker, @legendary)
    want_by_goal(@buyer, @legendary)

    assert_equal [ ref(@rare), ref(@legendary), ref(@epic) ], table(@epic => 1, @rare => 1, @legendary => 1).map(&:ref)
  end

  test "editions of one card both read its orders" do
    season = published_season!(number: 2)
    later = Catalog::CardSeasonFacts.call.find(insert_card_seasons!([ { card_id: @rare.card_id, season_id: season.id, prestige_score: 0.7, rating: 80.0,
      rarity: @rare.rarity_before_type_cast, number: @rare.number } ]).sole)
    hold(@seller, @rare.id)
    hold(@seller, later.id)
    place(@buyer, @rare, 900)
    place(@seeker, @rare, 800)

    assert_equal [ [ ref(@rare), [ 900, 800 ] ], [ ref(later), [ 900, 800 ] ] ], table(@rare => 1, later => 1).map { [ it.ref, it.backing ] }
  end

  test "the seller's own orders and a removed player's never back a line" do
    hold(@seller, @rare.id)
    place(@seller, @rare, 900)
    place(accounts_players(:banned), @rare, 950)

    assert_empty table(@rare => 1).sole.backing
  end

  test "a Common or an Uncommon set apart draws no line" do
    common, uncommon = catalog_card_seasons(:common_card_one), catalog_card_seasons(:uncommon_card_one)
    [ common, uncommon, @rare ].each { hold(@seller, it.id) }
    want_by_goal(@seeker, common)

    assert_equal [ ref(@rare) ], table(common => 1, uncommon => 1, @rare => 1).map(&:ref)
  end

  test "copies are clamped to those still free, a line with none dropped, and a line nobody wants kept at zero seekers" do
    hold(@seller, @rare.id, 3, reserved: 2)
    hold(@seller, @epic.id, 1, reserved: 1)
    hold(@seller, @legendary.id)

    lines = table(@rare => 3, @epic => 1, @legendary => 1)

    assert_equal [ [ ref(@legendary), 1, 0 ], [ ref(@rare), 1, 0 ] ], lines.map { [ it.ref, it.copies, it.seekers ] }
  end

  test "nothing asked or nothing held draws nothing" do
    assert_empty table({})
    assert_empty table(@rare => 1)
  end
end
