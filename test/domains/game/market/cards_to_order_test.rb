require "test_helper"
require_relative "../../../support/game_sets"
require_relative "../../../support/holdings"
require_relative "../../../support/market"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_orders"

class Game::Market::CardsToOrderTest < ActiveSupport::TestCase
  include GameSets
  include Holdings
  include MarketAuctions
  include MarketOrders
  include MarketSettings

  setup do
    @player = accounts_players(:player)
    @seasons = %i[rare_card_one common_card_one uncommon_card_one portal_one legendary_card_one].map { catalog_card_seasons(it) }
    @rare, _common, _uncommon, @epic, @legendary = @seasons
    insert_set(@seasons.map(&:id), { complete: 5 })
    Game::AddGoal.new.call(player: @player, kind: "theme", key: "roguelike").value!
    open_market!
    fund!(@player, 10_000)
  end

  def cards(player = @player) = Game::Market::CardsToOrder.call(player, Game::GoalNeeds.call(@player), locale: :en)

  def titles = cards.values.sole.map(&:title)

  test "the missing cards the market sells of each goal in set order, as card views by slug" do
    hold(@player, @epic.id)

    assert_equal [ Game::Goal.sole.id ], cards.keys
    assert_equal [ "Blue Depths", "Golden Crown" ], titles
    assert_equal %w[blue-depths golden-crown], cards.values.sole.map(&:id)
  end

  test "a missing card published only as a Common or an Uncommon is left out" do
    assert_empty titles & [ "Tin Soldier", "Green Hills" ]
  end

  test "a card the player has an open order on is skipped; a served or cancelled order skips nothing" do
    order!(@player, @rare, 100)
    order!(@player, @epic, 300)
      .update_columns(status: "served", seller_id: buyer!.id, served_card_season_id: @epic.id, served_at: Time.current, average_after_sale: 300)
    order!(@player, @legendary, 100).update_columns(status: "cancelled")
    order!(buyer!.tap { fund!(it, 1_000) }, @epic, 300)

    assert_equal [ "Portal", "Golden Crown" ], titles
  end

  test "a card whose order is past its end but not yet expired is offered again" do
    order!(@player, @rare, 100).update_columns(expires_at: 1.minute.ago)

    assert_includes titles, "Blue Depths"
  end

  test "nothing while the market is suspended or was never opened, nor for a visitor" do
    assert_equal({}, cards(nil))

    close_market!
    assert_equal({}, cards)

    forget_market!
    assert_equal({}, cards)
  end
end
