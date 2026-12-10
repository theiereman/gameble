require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/market/test/support/market_auctions"

module CancelledOrder
  extend ActiveSupport::Concern

  include MarketSettings
  include MarketAuctions

  included do
    setup do
      @player = accounts_players(:player)
      @settings = open_market!
      fund!(@player, 1_000)
      @order = Game::Market::PlaceOrder.new.call(player: @player, card_id: catalog_cards(:rare_card).id, price: 300, settings_token: @settings.token).value!
    end
  end

  def cancel(player: @player, order_id: @order.id) = Game::Market::CancelOrder.new.call(player:, order_id:)
end
