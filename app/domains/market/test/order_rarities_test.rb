require "test_helper"
require "support/market"

class Game::Market::OrderRaritiesTest < ActiveSupport::TestCase
  include MarketSettings

  def fixture = JSON.parse(File.read(Rails.root.join("test/fixtures/files/order_reaching.json")))

  test "each case of the fixture reaches the sold rarities Order.reaching gives, among those its card is published at" do
    minimums = fixture["minimums"].transform_keys { :"minimum_price_#{it}" }
    settings = open_market!(**minimums)
    orders = fixture["cases"].to_h do |row|
      order = Game::Market::Order.create!(player_id: accounts_players(:player).id, card_id: catalog_cards(:rare_card).id, settings:, price: row["price"],
        expires_at: 1.day.from_now, status: "cancelled")
      [ order.id, row ]
    end

    Game::Market::OrderRarities.call(orders.keys).each do |id, rarities|
      assert_equal orders[id]["reached"] & [ "rare" ], rarities.map(&:to_s), orders[id].inspect
    end
  end

  test "an order on a card published only as a rare reaches nothing below the rare minimum" do
    settings = open_market!
    below = Game::Market::Order.create!(player_id: accounts_players(:player).id, card_id: catalog_cards(:rare_card).id, settings:,
      price: settings.minimum_price_rare - 1, expires_at: 1.day.from_now, status: "cancelled")
    at = Game::Market::Order.create!(player_id: accounts_players(:player).id, card_id: catalog_cards(:rare_card).id, settings:,
      price: settings.minimum_price_rare, expires_at: 1.day.from_now, status: "cancelled")

    assert_equal({ below.id => [], at.id => [ :rare ] }, Game::Market::OrderRarities.call([ below.id, at.id ]))
  end

  test "an order on a card published only below Rare reaches nothing, whatever its price" do
    settings = open_market!
    orders = %i[common_card uncommon_card].map do |card|
      Game::Market::Order.create!(player_id: accounts_players(:player).id, card_id: catalog_cards(card).id, settings:, price: settings.minimum_price_legendary,
        expires_at: 1.day.from_now, status: "cancelled")
    end

    assert_equal orders.to_h { [ it.id, [] ] }, Game::Market::OrderRarities.call(orders.map(&:id))
  end

  test "no order reaches nothing" do
    assert_equal({}, Game::Market::OrderRarities.call([]))
  end
end
