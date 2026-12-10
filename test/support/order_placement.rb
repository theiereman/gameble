require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/market/test/support/market_auctions"

module OrderPlacement
  extend ActiveSupport::Concern

  include MarketSettings
  include MarketAuctions

  included do
    setup do
      @player = accounts_players(:player)
      @card = catalog_cards(:rare_card)
      @settings = open_market!(order_duration_days: 7)
      fund!(@player, 1_000)
    end
  end

  def place(price = 100, player: @player, card_id: @card.id, settings_token: @settings.token)
    Game::Market::PlaceOrder.new.call(player:, card_id:, price:, settings_token:)
  end
end
