require_relative "../../../accounts/test/support/player_records"
require "support/singleton_stub"

# Buy orders straight into the table, their price held as PlaceOrder holds it: the arrangement of the tests that serve orders.
#
#   order!(buyer, catalog_card_seasons(:rare_card_one), 900)   # an open order on the edition's card
#   buyer!                                                     # another player to place one
module MarketOrders
  include PlayerRecords
  include SingletonStub

  def order!(player, card_season, price, settings: Game::Market::CurrentSettings.call, created_at: Time.current, expires_at: 7.days.from_now)
    order = Game::Market::Order.create!(player_id: player.id, card_id: card_season.card_id, settings:, price:, created_at:, expires_at:)
    Game::Market::Ledger.post(Game::Market::Ledger::Entry.new(player_id: player.id, kind: :hold, available_delta: -price, committed_delta: price,
      order_id: order.id, settings_id: settings.id))
    order
  end

  def buyer! = create_player
  def order_count = Game::Market::Order.count
  def latest_order = Game::Market::Order.last
  def open_order = Game::Market::Order.find_by!(status: "open")

  def skip_order_ids_to(value)
    Game::Market::Order.connection.execute("SELECT setval(pg_get_serial_sequence('game_market_orders', 'id'), #{Integer(value)})")
  end

  def with_open_order_conflict(&) = stub_singleton(Game::Market::Order, :create!, proc { raise ActiveRecord::RecordNotUnique }, &)

  def unfunded_order!(player, card_season, price:, settings: Game::Market::CurrentSettings.call, expires_at: 7.days.from_now)
    Game::Market::Order.create!(player_id: player.id, card_id: card_season.card_id, settings:, price:, expires_at:)
  end

  def sole_order = Game::Market::Order.sole
  def order_player_ids(order) = Game::Market::Order.where(id: order.id).pluck(:player_id)
end
