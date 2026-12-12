require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/market/test/support/market_auctions"

module RepricedOrder
  extend ActiveSupport::Concern

  include MarketSettings
  include MarketAuctions

  included do
    setup do
      @player = accounts_players(:player)
      @settings = open_market!(order_duration_days: 7)
      fund!(@player, 350)
      @order = Game::Market::PlaceOrder.new.call(player: @player, card_id: catalog_cards(:rare_card).id, price: 100, settings_token: @settings.token).value!
    end
  end

  def reprice(price, player: @player, order_id: @order.id, settings_token: @settings.token)
    Game::Market::RepriceOrder.new.call(player:, order_id:, price:, settings_token:)
  end
end
